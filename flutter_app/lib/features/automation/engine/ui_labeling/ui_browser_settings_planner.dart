import 'ui_semantic_models.dart';

/// QUÉ HACE: Planificador táctico para Ajustes de Android (switches idempotentes,
///   sliders por porcentaje) y Navegadores Web Mobile (barra URL, cookies, seguridad).
/// CÓMO FUNCIONA: Empareja switches con su etiqueta en la misma fila horizontal
///   (`|deltaRelY| <= 0.06`), verifica `checked` antes de tocar y valida que el
///   destino no caiga sobre una acción peligrosa (`DANGEROUS_ACTION_GUARD`).
/// POR QUÉ EXISTE: Aplica SRP para evitar apagar un ajuste que ya estaba encendido
///   o ejecutar pagos/eliminaciones sin confirmación del usuario.

/// Resultado idempotente al planificar un cambio de interruptor ON/OFF.
final class PlannedToggleAction {
  const PlannedToggleAction({
    required this.found,
    required this.alreadyInDesiredState,
    required this.reason,
    this.currentChecked,
    this.tapBounds,
  });

  final bool found;
  final bool alreadyInDesiredState;
  final bool? currentChecked;
  final List<int>? tapBounds;
  final String reason;
}

/// Coordenada exacta para posicionar un slider (brillo, volumen, etc.).
final class PlannedSliderAction {
  const PlannedSliderAction({
    required this.targetX,
    required this.targetY,
    required this.percent,
    required this.bounds,
  });

  final int targetX;
  final int targetY;
  final double percent;
  final List<int> bounds;
}

/// Planificador puro para ajustes de sistema y navegación web móvil.
final class UiBrowserSettingsPlanner {
  const UiBrowserSettingsPlanner();

  /// Planifica activar/desactivar un switch de Ajustes de forma idempotente.
  PlannedToggleAction planToggleSwitch(
    LabeledScreenSnapshot snapshot, {
    required String settingLabel,
    required bool desiredOn,
  }) {
    final query = settingLabel.toLowerCase().trim();
    final switches = snapshot.allOf(UiComponentRole.toggleSwitch, minConfidence: 0.70);
    if (switches.isEmpty) {
      return const PlannedToggleAction(
        found: false,
        alreadyInDesiredState: false,
        reason: 'No se detectó ningún interruptor visible en pantalla.',
      );
    }

    // Buscar nodo de texto cuyo label coincida con el ajuste pedido.
    NormalizedUiNode? labelNode;
    for (final n in snapshot.allNodes) {
      if (n.combinedLabel.contains(query)) {
        labelNode = n;
        break;
      }
    }

    LabeledUiComponent? matchedSwitch;
    if (labelNode != null) {
      final targetY = snapshot.viewport.relY(labelNode.bounds);
      var bestDy = 1.0;
      for (final sw in switches) {
        final dy = (snapshot.viewport.relY(sw.bounds) - targetY).abs();
        if (dy <= 0.06 && dy < bestDy) {
          bestDy = dy;
          matchedSwitch = sw;
        }
      }
    } else if (switches.length == 1) {
      matchedSwitch = switches.first;
    }

    if (matchedSwitch == null) {
      return PlannedToggleAction(
        found: false,
        alreadyInDesiredState: false,
        reason: 'No se encontró interruptor alineado con "$settingLabel".',
      );
    }

    final current = matchedSwitch.node.checked;
    if (current == desiredOn) {
      return PlannedToggleAction(
        found: true,
        alreadyInDesiredState: true,
        currentChecked: current,
        reason: '"$settingLabel" ya está ${desiredOn ? "activado" : "desactivado"}; no se toca.',
      );
    }

    return PlannedToggleAction(
      found: true,
      alreadyInDesiredState: false,
      currentChecked: current,
      tapBounds: matchedSwitch.bounds,
      reason: 'Cambiar "$settingLabel" de ${current ? "ON" : "OFF"} a ${desiredOn ? "ON" : "OFF"}.',
    );
  }

  /// Calcula el punto `(x, y)` exacto dentro del slider para un porcentaje `0.0..1.0`.
  PlannedSliderAction? planSliderTarget(
    LabeledScreenSnapshot snapshot, {
    required double targetPercent,
  }) {
    final slider = snapshot.bestOf(UiComponentRole.sliderControl, minConfidence: 0.75);
    if (slider == null) return null;
    final pct = targetPercent.clamp(0.02, 0.98);
    final b = slider.bounds;
    final x = (b[0] + (b[2] - b[0]) * pct).round();
    final y = ((b[1] + b[3]) / 2).round();
    return PlannedSliderAction(targetX: x, targetY: y, percent: pct, bounds: b);
  }

  /// Localiza la barra URL real del navegador (separada de buscadores web internos).
  LabeledUiComponent? planBrowserUrlBar(LabeledScreenSnapshot snapshot) =>
      snapshot.bestOf(UiComponentRole.browserUrlBar, minConfidence: 0.65);

  /// Localiza el botón del banner de cookies si bloquea la página web.
  LabeledUiComponent? planCookieConsent(LabeledScreenSnapshot snapshot) =>
      snapshot.bestOf(UiComponentRole.cookieConsentButton, minConfidence: 0.75);

  /// Verifica que las coordenadas a tocar no caigan sobre una acción destructiva/pago.
  bool isSafeToTap(LabeledScreenSnapshot snapshot, List<int> tapBounds) {
    final cx = (tapBounds[0] + tapBounds[2]) / 2.0;
    final cy = (tapBounds[1] + tapBounds[3]) / 2.0;
    for (final c in snapshot.components) {
      if (c.role != UiComponentRole.dangerousAction &&
          c.role != UiComponentRole.passwordInput) {
        continue;
      }
      final b = c.bounds;
      if (cx >= b[0] && cx <= b[2] && cy >= b[1] && cy <= b[3]) return false;
    }
    return true;
  }
}
