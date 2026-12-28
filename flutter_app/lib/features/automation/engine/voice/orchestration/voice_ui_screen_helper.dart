/// Helpers de inspección y toque por etiqueta sobre AccessibilityService.
///
/// QUÉ HACE: verifica encabezados de chat activo (`verifyActiveChatHeader`)
/// y toca controles visibles por coincidencia de texto/descripción (`tapByLabel`).
/// CÓMO FUNCIONA: consulta `agentDumpSnapshot()` y reutiliza `parseBounds`/`tapBounds`.
/// POR QUÉ EXISTE: mantiene `voice_ui_input_helper.dart` por debajo de 200 líneas (SRP).
library;

import '../../../../../core/services/nano_runtime_api.dart';
import 'voice_ui_input_helper.dart';
import 'voice_whatsapp_ui_matcher.dart';
import 'voice_whatsapp_ui_scanner.dart';

abstract final class VoiceUiScreenHelper {
  /// Comprueba si `AgentAccessibilityService` está conectado (con 1 reintento breve
  /// por si Android está reconectando el binder), sin abrir Ajustes automáticamente.
  static Future<bool> isAccessibilityConnected() async {
    final runtime = NanoRuntimeApi.instance;
    if ((await runtime.agentStatus())?['connected'] == true) return true;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return (await runtime.agentStatus())?['connected'] == true;
  }

  /// Verifica de forma estricta que el encabezado del chat abierto corresponda
  /// a TODOS los tokens de [expectedContact] (evita confundir apellidos o nombres).
  static Future<bool> verifyActiveChatHeader(String expectedContact) async {
    final nodes = (await NanoRuntimeApi.instance.agentDumpSnapshot())?['nodes'];
    if (nodes is! List) return false;
    final header = VoiceWhatsAppUiScanner.readActiveChatHeader(nodes);
    if (header != null) {
      return VoiceWhatsAppUiMatcher.headerMatchesQuery(header, expectedContact);
    }
    for (final raw in nodes) {
      if (raw is! Map) continue;
      final b = VoiceUiInputHelper.parseBounds(raw['bounds']);
      if (b == null || b[1] > 320 || b[0] < 100) continue;
      final label = VoiceWhatsAppUiMatcher.extractPrimaryLabel(raw);
      if (label.length >= 2 &&
          VoiceWhatsAppUiMatcher.headerMatchesQuery(label, expectedContact)) {
        return true;
      }
    }
    return false;
  }

  /// Devuelve el encabezado real en pantalla si NO coincide con ninguno de los
  /// nombres esperados (`null` si coincide o si no hay encabezado de chat visible).
  static Future<String?> findMismatchedChatHeader(List<String> expectedNames) async {
    final nodes = (await NanoRuntimeApi.instance.agentDumpSnapshot())?['nodes'];
    if (nodes is! List) return null;
    final header = VoiceWhatsAppUiScanner.readActiveChatHeader(nodes);
    if (header == null) return null;
    final matches = expectedNames.any(
      (name) => name.trim().isNotEmpty && VoiceWhatsAppUiMatcher.headerMatchesQuery(header, name),
    );
    return matches ? null : header;
  }

  /// Toca un botón u opción visible cuyo `text` o `desc` coincida con [query],
  /// revalidando identidad del nodo con `agentClickTarget` antes de caer a bounds.
  static Future<bool> tapByLabel(String query) async {
    final tokens = query
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-záéíóúüñ0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toList();
    if (tokens.isEmpty) return false;
    final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
    final nodes = snap?['nodes'];
    if (nodes is! List) return false;
    final fallbackPkg = (snap?['package'] ?? '').toString();
    Map<dynamic, dynamic>? bestNode;
    List<int>? bestBounds;
    var bestHits = 0;
    for (final raw in nodes) {
      if (raw is! Map || raw['clickable'] != true) continue;
      final label = '${raw['text'] ?? ''} ${raw['desc'] ?? raw['description'] ?? ''}'
          .toLowerCase();
      final hits = tokens.where(label.contains).length;
      if (hits > bestHits) {
        final b = VoiceUiInputHelper.parseBounds(raw['bounds']);
        if (b != null) {
          bestHits = hits;
          bestBounds = b;
          bestNode = raw;
        }
      }
    }
    if (bestBounds == null || bestNode == null) return false;
    final clickRes = await NanoRuntimeApi.instance.agentClickTarget(
      packageName: (bestNode['package'] ?? fallbackPkg).toString(),
      resourceId: (bestNode['id'] ?? bestNode['resourceId'] ?? '').toString(),
      className: (bestNode['type'] ?? bestNode['className'] ?? '').toString(),
      text: (bestNode['text'] ?? '').toString(),
      description: (bestNode['desc'] ?? bestNode['description'] ?? '').toString(),
      bounds: bestBounds,
    );
    if (clickRes?['ok'] == true) return true;
    return VoiceUiInputHelper.tapBounds(bestBounds);
  }
}
