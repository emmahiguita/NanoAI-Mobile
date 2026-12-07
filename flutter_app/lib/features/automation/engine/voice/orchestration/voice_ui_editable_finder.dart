/// Selección pura del mejor campo editable dentro de un snapshot de Accesibilidad.
///
/// QUÉ HACE: entre todos los nodos de pantalla elige la barra de escritura más
/// probable (chat > búsqueda, enfocada > no enfocada, inferior > superior) y lee
/// el texto actual del editor enfocado.
/// CÓMO FUNCIONA: recorre la lista `nodes` de `agentDumpSnapshot()` y asigna un
/// puntaje por señales verificables (foco, palabras clave, posición). No llama a
/// canales Android, por eso es determinista y reutilizable.
/// POR QUÉ EXISTE: separa "decidir dónde escribir" de "escribir" (SRP) y mantiene
/// `voice_ui_input_helper.dart` por debajo de 200 líneas.
library;

import 'voice_ui_input_keywords.dart';

/// Candidato a barra de escritura: id Android, rectángulo, foco y puntaje.
typedef EditableCandidate = ({
  String resId,
  List<int> bounds,
  bool focused,
  int score,
});

abstract final class VoiceUiEditableFinder {
  /// Convierte `[left, top, right, bottom]` a enteros; `null` si no es válido.
  /// Bug corregido: antes un valor no numérico lanzaba excepción en el cast.
  static List<int>? parseBounds(Object? raw) {
    if (raw is! List || raw.length < 4) return null;
    final out = <int>[];
    for (var i = 0; i < 4; i++) {
      final v = raw[i];
      if (v is! num) return null;
      out.add(v.toInt());
    }
    return out;
  }

  /// Devuelve el editable con mayor puntaje, o `null` si la pantalla no tiene ninguno.
  static EditableCandidate? pickBest(List<dynamic> nodes) {
    EditableCandidate? best;
    for (final raw in nodes) {
      if (raw is! Map) continue;
      // Ocultos o deshabilitados no pueden recibir texto.
      if (raw['visible'] == false || raw['enabled'] == false) continue;
      if (!_isEditable(raw)) continue;
      final bounds = parseBounds(raw['bounds']);
      // Rectángulos vacíos = nodos fuera de pantalla o colapsados.
      if (bounds == null || bounds[2] <= bounds[0] || bounds[3] <= bounds[1]) continue;
      final score = _score(raw, bounds);
      if (best == null || score > best.score) {
        best = (
          resId: '${raw['id'] ?? raw['resourceId'] ?? ''}',
          bounds: bounds,
          focused: raw['focused'] == true,
          score: score,
        );
      }
    }
    return best;
  }

  /// Texto actual del editor enfocado (`''` si no hay foco). Sirve para detectar
  /// si una escritura "incierta" ya quedó aplicada y evitar duplicarla.
  static String focusedEditableText(List<dynamic> nodes) {
    for (final raw in nodes) {
      if (raw is Map && raw['focused'] == true && _isEditable(raw)) {
        return '${raw['text'] ?? ''}';
      }
    }
    return '';
  }

  /// Un nodo es editable si Android lo marca así, es un EditText o el `:id/entry` de WhatsApp.
  static bool _isEditable(Map<dynamic, dynamic> raw) {
    final id = '${raw['id'] ?? raw['resourceId'] ?? ''}'.toLowerCase();
    final type = '${raw['type'] ?? raw['className'] ?? ''}';
    return raw['editable'] == true || id.endsWith(':id/entry') || type.contains('EditText');
  }

  /// Puntaje: foco +100, palabra de chat +40 (o búsqueda +20), mitad inferior +15.
  static int _score(Map<dynamic, dynamic> raw, List<int> bounds) {
    final id = '${raw['id'] ?? raw['resourceId'] ?? ''}'.toLowerCase();
    final label = '${raw['text'] ?? ''} ${raw['desc'] ?? raw['description'] ?? ''}'.toLowerCase();
    bool has(List<String> keys) => keys.any((k) => id.contains(k) || label.contains(k));
    var score = 10;
    if (raw['focused'] == true) score += 100;
    if (has(VoiceUiInputKeywords.composeFields)) {
      score += 40;
    } else if (has(VoiceUiInputKeywords.searchFields)) {
      score += 20;
    }
    // La barra de chat suele estar abajo; los buscadores arriba.
    if (bounds[1] > 400) score += 15;
    return score;
  }
}
