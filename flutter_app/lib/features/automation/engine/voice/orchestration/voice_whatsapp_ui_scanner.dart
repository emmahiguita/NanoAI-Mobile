/// Escáner universal del árbol Accessibility de WhatsApp y Telegram.
///
/// QUÉ HACE: analiza los nodos visibles para distinguir chat abierto, pantalla de
/// búsqueda o bandeja principal y elige el mejor contacto descartando editores,
/// barras superiores, pestañas y avatares.
/// CÓMO FUNCIONA: combina `resource-id`s de WhatsApp con geometría de Telegram,
/// delegando el texto a [VoiceWhatsAppUiMatcher] y los botones a [VoiceWhatsAppUiControls].
/// POR QUÉ EXISTE: evita confundir el buscador superior de Telegram con un chat
/// abierto manteniendo este archivo por debajo de 190 líneas (SRP).
library;

import 'dart:math' as math;

import '../../ui_labeling/ui_semantic_labeler_engine.dart';
import 'voice_ui_input_helper.dart';
import 'voice_whatsapp_ui_controls.dart';
import 'voice_whatsapp_ui_matcher.dart';

/// Contacto detectado en pantalla con su rectángulo táctil, puntaje y señal de ambigüedad.
typedef UiContactMatch = ({
  String label,
  List<int> bounds,
  double score,
  bool isAmbiguous,
});

abstract final class VoiceWhatsAppUiScanner {
  static const UiSemanticLabeler _labeler = DefaultUiSemanticLabeler();

  /// QUÉ HACE: lee el nombre del encabezado cuando hay un chat realmente abierto.
  static String? readActiveChatHeader(List<dynamic> nodes) {
    final labeled = _labeler.labelScreen(nodes);
    for (final raw in nodes) {
      if (raw is! Map) continue;
      if (_idOf(raw).contains('conversation_contact_name')) {
        final clean = VoiceWhatsAppUiMatcher.stripMarks('${raw['text'] ?? ''}');
        if (clean.isNotEmpty) return clean;
      }
    }
    if (!labeled.hasActiveChatComposer) return null;

    final maxHeaderY = (labeled.viewport.height * 0.16).round();
    String? descFallback;
    for (final raw in nodes) {
      if (raw is! Map) continue;
      final b = VoiceUiInputHelper.parseBounds(raw['bounds']);
      if (b == null || b[1] >= maxHeaderY || b[0] < 100) continue;
      final label = VoiceWhatsAppUiMatcher.extractPrimaryLabel(raw);
      final norm = VoiceWhatsAppUiMatcher.normalize(label);
      if (label.length < 2 ||
          label.length > 60 ||
          VoiceWhatsAppUiControls.backLabels.contains(label.toLowerCase()) ||
          VoiceWhatsAppUiMatcher.ignoredChromeLabels.contains(norm) ||
          VoiceWhatsAppUiMatcher.isStatusSubtitle(label)) {
        continue;
      }
      if ('${raw['type'] ?? raw['className'] ?? ''}'.contains('TextView')) return label;
      descFallback ??= label;
    }
    return descFallback;
  }

  /// QUÉ HACE: detecta si WhatsApp o Telegram están en su pantalla de búsqueda.
  static bool isSearchScreenOpen(List<dynamic> nodes) {
    final labeled = _labeler.labelScreen(nodes);
    if (labeled.hasActiveSearchBar) return true;
    return nodes.any((raw) => raw is Map && _idOf(raw).contains('wds_toolbar_nav_button'));
  }

  /// QUÉ HACE: confirma que estamos en la bandeja principal de chats (no en chat ni búsqueda).
  static bool isMainChatListVisible(List<dynamic> nodes) {
    final hasNavBack = nodes.any((r) => r is Map && _idOf(r).contains('wds_toolbar_nav_button'));
    if (readActiveChatHeader(nodes) != null || isSearchScreenOpen(nodes) || hasNavBack) {
      return false;
    }
    return nodes.any((raw) {
      if (raw is! Map) return false;
      final id = _idOf(raw);
      if (id.contains('my_search_bar') ||
          id.contains('search_bar_inner_layout') ||
          id.contains('search_text') ||
          id.contains('conversations_row_contact_name')) {
        return true;
      }
      final b = VoiceUiInputHelper.parseBounds(raw['bounds']);
      final desc = '${raw['desc'] ?? raw['description'] ?? ''}'.toLowerCase().trim();
      return b != null && b[1] < 300 && (desc == 'buscar' || desc == 'search');
    });
  }

  static List<int>? findBackButtonBounds(List<dynamic> nodes) =>
      VoiceWhatsAppUiControls.findBackButtonBounds(nodes);

  static List<int>? findSearchBarBounds(List<dynamic> nodes) =>
      VoiceWhatsAppUiControls.findSearchBarBounds(nodes);

  static List<int>? findChatsTabBounds(List<dynamic> nodes) =>
      VoiceWhatsAppUiControls.findChatsTabBounds(nodes);

  /// QUÉ HACE: elige el contacto con mejor coincidencia dentro de `[minY, maxY)`.
  static UiContactMatch? findBestContact(
    List<dynamic> nodes,
    String query, {
    double minScore = 0.65,
    int minY = 270,
    int maxY = 2160,
  }) {
    final normQuery = VoiceWhatsAppUiMatcher.normalize(query);
    final qTokens = normQuery.split(RegExp(r'\s+')).where((t) => t.length >= 2).toList();
    if (qTokens.isEmpty) return null;
    final hasWaRows = nodes.any((r) => r is Map && _idOf(r).contains('conversations_row_contact_name'));

    UiContactMatch? best;
    var secondBest = 0.0;
    for (final raw in nodes) {
      if (raw is! Map || raw['editable'] == true) continue;
      final id = _idOf(raw);
      if (_isIgnoredNode(id, '${raw['type'] ?? raw['className'] ?? ''}')) continue;
      if (hasWaRows && !id.contains('conversations_row_contact_name')) continue;
      final bounds = VoiceUiInputHelper.parseBounds(raw['bounds']);
      if (bounds == null || bounds[1] < minY || bounds[1] >= maxY) continue;

      final candidate = _scoreNodeLabel(raw, normQuery, qTokens);
      if (candidate == null || candidate.score < minScore) continue;
      final normLabel = VoiceWhatsAppUiMatcher.normalize(candidate.label);

      if (best == null || candidate.score > best.score) {
        if (best != null && VoiceWhatsAppUiMatcher.normalize(best.label) != normLabel) {
          secondBest = math.max(secondBest, best.score);
        }
        best = (label: candidate.label, bounds: bounds, score: candidate.score, isAmbiguous: false);
      } else if (VoiceWhatsAppUiMatcher.normalize(best.label) != normLabel &&
          candidate.score > secondBest) {
        secondBest = candidate.score;
      }
    }
    if (best == null) return null;
    final ambiguous = secondBest >= minScore && (best.score - secondBest) < 0.15;
    return (label: best.label, bounds: best.bounds, score: best.score, isAmbiguous: ambiguous);
  }

  static bool headerMatchesQuery(String header, String query) =>
      VoiceWhatsAppUiMatcher.headerMatchesQuery(header, query);

  static ({String label, double score})? _scoreNodeLabel(
    Map<dynamic, dynamic> raw,
    String normQuery,
    List<String> qTokens,
  ) {
    final primary = VoiceWhatsAppUiMatcher.extractPrimaryLabel(raw);
    if (primary.length < 2 ||
        primary.length > 60 ||
        VoiceWhatsAppUiMatcher.isStatusSubtitle(primary) ||
        VoiceWhatsAppUiMatcher.isTimestampOrNoise(primary)) {
      return null;
    }
    final normPrimary = VoiceWhatsAppUiMatcher.normalize(primary);
    if (VoiceWhatsAppUiMatcher.ignoredChromeLabels.contains(normPrimary)) return null;
    var bestLabel = primary;
    var bestScore = VoiceWhatsAppUiMatcher.scoreCandidate(normPrimary, normQuery, qTokens);
    if (primary.contains(',')) {
      final head = primary.split(',').first.trim();
      final headScore = VoiceWhatsAppUiMatcher.scoreCandidate(
        VoiceWhatsAppUiMatcher.normalize(head),
        normQuery,
        qTokens,
      );
      if (head.length >= 2 && headScore >= bestScore) {
        bestLabel = head;
        bestScore = headScore;
      }
    }
    return (label: bestLabel, score: bestScore);
  }

  static bool _isIgnoredNode(String id, String type) =>
      type.contains('EditText') ||
      id.contains('search_input') ||
      id.contains('contact_photo') ||
      id.contains('contact_selector') ||
      id.contains('single_msg') ||
      id.contains('search_no_matches') ||
      id.contains('conversations_row_date') ||
      id.contains('conversation_contact_name') ||
      id.endsWith(':id/title');

  static String _idOf(Map<dynamic, dynamic> raw) => '${raw['id'] ?? raw['resourceId'] ?? ''}';
}
