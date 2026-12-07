import 'ui_semantic_models.dart';

/// QUÉ HACE: Define los contratos SOLID (DIP + OCP) del motor de etiquetado
///   semántico de componentes UI Android.
/// CÓMO FUNCIONA: Permite registrar reglas de puntuación independientes
///   (`UiNodeScoringRule`) y consultar el contexto espacial de botones vecinos
///   (`UiLabelingContext`) sin acoplar el motor a una app específica.
/// POR QUÉ EXISTE: Facilita agregar nuevos roles o reglas (ej. formularios de
///   pago o controles multimedia) sin modificar `DefaultUiSemanticLabeler`.
final class UiLabelingContext {
  const UiLabelingContext({
    required this.viewport,
    this.auxComponents = const [],
  });

  final UiViewportMetrics viewport;
  final List<LabeledUiComponent> auxComponents;

  /// Comprueba si existe un componente auxiliar alineado verticalmente cerca de `bounds`.
  bool hasNearbyRole(
    UiComponentRole role,
    List<int> bounds, {
    double maxRelDeltaY = 0.08,
    bool requireRightOf = false,
  }) {
    final refY = viewport.relY(bounds);
    for (final c in auxComponents) {
      if (c.role != role) continue;
      final dy = (viewport.relY(c.bounds) - refY).abs();
      if (dy > maxRelDeltaY) continue;
      if (requireRightOf && c.bounds[0] < bounds[0]) continue;
      return true;
    }
    return false;
  }
}

/// Puntaje candidato emitido por una regla sobre un nodo individual.
final class UiRoleScore {
  const UiRoleScore({
    required this.role,
    required this.confidence,
    required this.signals,
  });

  final UiComponentRole role;
  final double confidence;
  final List<String> signals;
}

/// Contrato OCP para una regla de clasificación de un rol de componente UI.
abstract interface class UiNodeScoringRule {
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context);
}

/// Contrato DIP del servicio principal de etiquetado semántico de pantallas.
abstract interface class UiSemanticLabeler {
  LabeledScreenSnapshot labelScreen(List<dynamic> rawNodes);
}
