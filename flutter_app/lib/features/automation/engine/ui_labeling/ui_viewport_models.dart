import 'dart:math' as math;

/// QUÉ HACE: Modela el viewport real de la pantalla Android y los nodos de
///   accesibilidad normalizados para evaluación uniforme en reglas de etiquetado.
/// CÓMO FUNCIONA: Deduce ancho/alto efectivos desde los `bounds` visibles y
///   convierte cualquier rectángulo en proporciones relativas (`0.0..1.0`).
/// POR QUÉ EXISTE: Aplica SRP separando geometría y normalización de nodos de los
///   roles semánticos, eliminando umbrales rígidos en píxeles fijos.
enum UiScreenZone { topBar, content, bottomBar }

/// Dimensiones reales del viewport deducidas de los `bounds` del snapshot actual.
final class UiViewportMetrics {
  const UiViewportMetrics({required this.width, required this.height});

  final int width;
  final int height;

  double relX(List<int> b) => width > 0 ? ((b[0] + b[2]) / 2.0) / width : 0.0;
  double relY(List<int> b) => height > 0 ? ((b[1] + b[3]) / 2.0) / height : 0.0;
  double relTop(List<int> b) => height > 0 ? b[1] / height : 0.0;
  double relWidth(List<int> b) => width > 0 ? (b[2] - b[0]) / width : 0.0;
  double relHeight(List<int> b) => height > 0 ? (b[3] - b[1]) / height : 0.0;

  UiScreenZone zoneOf(List<int> b) {
    final y = relY(b);
    if (y <= 0.22) return UiScreenZone.topBar;
    if (y >= 0.72) return UiScreenZone.bottomBar;
    return UiScreenZone.content;
  }

  /// Estima el tamaño real de pantalla tomando el máximo `right` y `bottom` válido.
  factory UiViewportMetrics.fromBounds(Iterable<List<int>> allBounds) {
    var maxW = 1080;
    var maxH = 2200;
    var found = false;
    for (final b in allBounds) {
      if (b.length != 4) continue;
      if (!found) {
        maxW = math.max(320, b[2]);
        maxH = math.max(480, b[3]);
        found = true;
      } else {
        maxW = math.max(maxW, b[2]);
        maxH = math.max(maxH, b[3]);
      }
    }
    return UiViewportMetrics(width: maxW, height: maxH);
  }
}

/// Nodo de accesibilidad ya normalizado para evaluación uniforme en todas las reglas.
final class NormalizedUiNode {
  const NormalizedUiNode({
    required this.index,
    required this.id,
    required this.type,
    required this.text,
    required this.desc,
    required this.hint,
    required this.bounds,
    required this.editable,
    required this.clickable,
    required this.scrollable,
    this.checkable = false,
    this.checked = false,
    required this.focusable,
    required this.focused,
    required this.visible,
    required this.enabled,
    required this.password,
    required this.supportsSetText,
    required this.selected,
  });

  final int index;
  final String id;
  final String type;
  final String text;
  final String desc;
  final String hint;
  final List<int> bounds;
  final bool editable;
  final bool clickable;
  final bool scrollable;
  final bool checkable;
  final bool checked;
  final bool focusable;
  final bool focused;
  final bool visible;
  final bool enabled;
  final bool password;
  final bool supportsSetText;
  final bool selected;

  int get width => bounds[2] - bounds[0];
  int get height => bounds[3] - bounds[1];
  int get area => math.max(0, width) * math.max(0, height);

  bool get isEditableLike =>
      editable || supportsSetText || type.contains('EditText');

  String get combinedLabel =>
      '$text $desc $hint'.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  String get primaryLabel {
    if (text.trim().isNotEmpty) return text.trim();
    if (hint.trim().isNotEmpty) return hint.trim();
    return desc.trim();
  }
}
