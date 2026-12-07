/// Buscador visual y sondeo combinado (XML + ML Kit OCR) para listas de chats.
///
/// QUÉ HACE: localiza un contacto en WhatsApp o Telegram combinando lectura del
/// árbol Accessibility con OCR local ML Kit cuando las filas se dibujan en Canvas
/// (como `DialogCell` y `ProfileSearchCell` en Telegram).
/// CÓMO FUNCIONA: calcula el límite vertical `maxY` para excluir el teclado IME
/// (Gboard) y la barra inferior de pestañas, y puntúa líneas vía [VoiceWhatsAppUiScanner].
/// POR QUÉ EXISTE: desacopla el sondeo híbrido XML+OCR y mantiene tanto este archivo
/// como `voice_whatsapp_ui_fallback.dart` por debajo de 175 líneas (SRP).
library;

import 'dart:math' as math;

import '../../platform/nano_ocr_api.dart';
import 'voice_ui_input_helper.dart';
import 'voice_whatsapp_ui_matcher.dart';
import 'voice_whatsapp_ui_scanner.dart';

abstract final class VoiceUiOcrContactFinder {
  // AccessibilityWindowInfo.TYPE_INPUT_METHOD en Android.
  static const _imeWindowType = 2;

  /// QUÉ HACE: calcula el borde inferior seguro (`maxY`) donde pueden mostrarse resultados.
  /// CÓMO FUNCIONA: corta 12 px sobre la ventana del teclado (`windowType == 2`) o usa
  /// 58 % de la altura en búsqueda y 88 % en bandeja (evitando sugerencias de Gboard y tabs).
  static int computeContentMaxY(
    List<dynamic> snapshotNodes, {
    required bool isSearch,
  }) {
    var screenH = 2400;
    int? imeTop;
    for (final raw in snapshotNodes) {
      if (raw is! Map) continue;
      final b = VoiceUiInputHelper.parseBounds(raw['bounds']);
      if (b == null) continue;
      if (b[3] > screenH) screenH = b[3];
      if (raw['windowType'] == _imeWindowType && b[3] > b[1] && b[1] > 400) {
        imeTop = imeTop == null ? b[1] : math.min(imeTop, b[1]);
      }
    }
    if (imeTop != null) return imeTop - 12;
    return isSearch ? (screenH * 0.58).round() : (screenH * 0.88).round();
  }

  /// QUÉ HACE: sondea [attempts] veces buscando [query] primero en XML y luego en OCR si [allowOcr].
  static Future<({UiContactMatch? match, bool usedOcr})> probeContact(
    String query, {
    required Future<List<dynamic>> Function() readNodes,
    required int attempts,
    required int delayMs,
    required bool allowOcr,
    required bool isSearch,
  }) async {
    for (var i = 0; i < attempts; i++) {
      final nodes = await readNodes();
      final xmlHit = VoiceWhatsAppUiScanner.findBestContact(nodes, query);
      if (xmlHit != null) return (match: xmlHit, usedOcr: false);
      if (allowOcr) {
        final ocrHit = await findContactByOcr(
          query,
          snapshotNodes: nodes,
          isSearch: isSearch,
        );
        if (ocrHit != null) return (match: ocrHit, usedOcr: true);
      }
      if (i + 1 < attempts) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
    return (match: null, usedOcr: false);
  }

  /// QUÉ HACE: ejecuta OCR en pantalla completa y puntúa las líneas útiles en `[280, maxY)`.
  static Future<UiContactMatch?> findContactByOcr(
    String query, {
    required List<dynamic> snapshotNodes,
    required bool isSearch,
    List<dynamic>? ocrOverride,
  }) async {
    List<dynamic>? rawLines;
    try {
      rawLines = ocrOverride ?? await NanoOcrApi.instance.ocrRegion(null);
    } catch (_) {
      return null;
    }
    if (rawLines == null || rawLines.isEmpty) return null;

    final maxY = computeContentMaxY(snapshotNodes, isSearch: isSearch);
    final candidates = <Map<String, dynamic>>[];
    for (final item in rawLines) {
      if (item is! Map) continue;
      final text = VoiceWhatsAppUiMatcher.stripMarks('${item['text'] ?? ''}');
      if (text.isEmpty ||
          VoiceWhatsAppUiMatcher.isTimestampOrNoise(text) ||
          VoiceWhatsAppUiMatcher.isStatusSubtitle(text)) {
        continue;
      }
      final bounds = VoiceUiInputHelper.parseBounds(item['bounds']);
      if (bounds != null) candidates.add({'text': text, 'bounds': bounds});
    }
    if (candidates.isEmpty) return null;
    return VoiceWhatsAppUiScanner.findBestContact(candidates, query, minY: 280, maxY: maxY);
  }
}
