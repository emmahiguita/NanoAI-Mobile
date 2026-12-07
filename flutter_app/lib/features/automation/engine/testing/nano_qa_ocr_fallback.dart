// nano_qa_ocr_fallback.dart — Respaldo visual OCR on-device (ML Kit) para vistas opacas.
//
// QUÉ HACE:
// Localiza y pulsa texto visible en pantalla usando el motor nativo ML Kit OCR
// (`NanoOcrApi.ocrRegion`) cuando el árbol de accesibilidad no expone nodos
// (WebViews opacos, resultados Flutter embebidos, Canvas o juegos).
//
// CÓMO FUNCIONA:
// Solicita una lectura OCR de pantalla completa al canal nativo (que captura
// screenshot API 30+ y corre ML Kit en un solo paso), busca coincidencia sin
// distinguir mayúsculas y devuelve el centro `(cx, cy)` o ejecuta `agentTapAt`.
//
// POR QUÉ EXISTE:
// Aplica el patrón Accessibility-first + ML Kit OCR fallback (SRP, < 80 líneas)
// sin añadir latencia cuando el árbol de accesibilidad ya contiene el control.
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../platform/nano_ocr_api.dart';

abstract final class NanoQaOcrFallback {
  /// Busca [text] en pantalla mediante ML Kit OCR priorizando el área central segura (evita headers/tarjetas cortadas).
  static Future<({int x, int y})?> findTextCenter(String text) async {
    final needle = text.trim().toLowerCase();
    if (needle.isEmpty) return null;
    final raw = await NanoOcrApi.instance.ocrRegion(null);
    if (raw == null || raw.isEmpty) return null;

    ({int x, int y})? best;
    var bestScore = -1;
    for (final entry in raw.whereType<Map<dynamic, dynamic>>()) {
      final recognized = (entry['text'] as String? ?? '').trim().toLowerCase();
      if (!recognized.contains(needle)) continue;
      final bounds = entry['bounds'];
      if (bounds is! List || bounds.length < 4) continue;
      final left = (bounds[0] as num).toInt();
      final top = (bounds[1] as num).toInt();
      final right = (bounds[2] as num).toInt();
      final bottom = (bounds[3] as num).toInt();
      if (right <= left || bottom <= top) continue;
      var score = recognized == needle ? 200 : 100;
      if (top >= 750 && bottom <= 2100) score += 80;
      if (recognized.contains('envío') || recognized.contains('de ')) score -= 50;
      if (score > bestScore) {
        bestScore = score;
        best = (x: (left + right) ~/ 2, y: (top + bottom) ~/ 2);
      }
    }
    return best;
  }

  /// Devuelve `true` si [text] es visible en pantalla vía OCR on-device.
  static Future<bool> isTextVisible(String text) async =>
      await findTextCenter(text) != null;

  /// Localiza [text] vía OCR y realiza un toque directo por coordenadas en su centro.
  static Future<bool> tapText(String text, NanoRuntimeApi runtime) async {
    final pt = await findTextCenter(text);
    if (pt == null) return false;
    return runtime.agentTapAt(pt.x, pt.y);
  }

  /// Intenta pulsar [needle] en el árbol accesible; si falla, descarta popups y usa OCR.
  static Future<bool> tapTextWithFallback({
    required String needle,
    required Future<bool> Function(String) tapAccessible,
    required Future<bool> Function() dismissPopup,
    required NanoRuntimeApi runtime,
  }) async {
    if (await tapAccessible(needle)) return true;
    if (await dismissPopup() && await tapAccessible(needle)) return true;
    return tapText(needle, runtime);
  }

  /// Comprueba visibilidad en accesibilidad; si falla, descarta popups y usa OCR.
  static Future<bool> isVisibleWithFallback({
    required String text,
    required Future<bool> Function(String) checkAccessible,
    required Future<bool> Function() dismissPopup,
  }) async {
    if (await checkAccessible(text)) return true;
    if (await dismissPopup() && await checkAccessible(text)) return true;
    return isTextVisible(text);
  }
}
