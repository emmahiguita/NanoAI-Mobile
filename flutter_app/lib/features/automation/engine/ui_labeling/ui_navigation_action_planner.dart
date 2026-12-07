import 'dart:math' as math;

import 'ui_semantic_models.dart';

/// QUÉ HACE: Planificador determinista de acciones seguras de navegación Android
///   (scroll, atrás inteligente, cierre de modales, confirmación y escritura segura).
/// CÓMO FUNCIONA: Consume un `LabeledScreenSnapshot` ya clasificado y calcula
///   coordenadas o acciones globales respetando márgenes anti-gestos del sistema
///   (barra de estado, gesto atrás lateral y píldora inferior de Android).
/// POR QUÉ EXISTE: Aplica SRP separando el etiquetado (qué hay en pantalla) de la
///   decisión táctica (cómo interactuar con precisión sin fallos ni cierres indeseados).

enum PlannedBackStrategy { tapCloseModal, tapToolbarBack, systemGlobalBack }

/// Decisión estructurada de retroceso con coordenadas si corresponde tocar UI.
final class PlannedBackAction {
  const PlannedBackAction({
    required this.strategy,
    required this.reason,
    this.tapBounds,
  });

  final PlannedBackStrategy strategy;
  final String reason;
  final List<int>? tapBounds;
}

/// Trayectoria segura de desplazamiento (swipe) calculada sobre el contenedor correcto.
final class PlannedScrollAction {
  const PlannedScrollAction({
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
    required this.durationMs,
    required this.reason,
  });

  final int startX;
  final int startY;
  final int endX;
  final int endY;
  final int durationMs;
  final String reason;
}

/// Planificador táctico puro sobre pantallas etiquetadas.
final class UiNavigationActionPlanner {
  const UiNavigationActionPlanner();

  /// Decide la forma más segura de retroceder: cerrar modal → botón Atrás → Back global.
  PlannedBackAction planBack(LabeledScreenSnapshot snapshot) {
    final closeBtn = snapshot.bestOf(UiComponentRole.closeButton, minConfidence: 0.72);
    if (closeBtn != null) {
      return PlannedBackAction(
        strategy: PlannedBackStrategy.tapCloseModal,
        reason: 'Modal/aviso detectado ("${closeBtn.node.primaryLabel}")',
        tapBounds: closeBtn.bounds,
      );
    }
    final backBtn = snapshot.bestOf(UiComponentRole.backButton, minConfidence: 0.65);
    if (backBtn != null) {
      return PlannedBackAction(
        strategy: PlannedBackStrategy.tapToolbarBack,
        reason: 'Botón Atrás visible en barra superior',
        tapBounds: backBtn.bounds,
      );
    }
    return const PlannedBackAction(
      strategy: PlannedBackStrategy.systemGlobalBack,
      reason: 'Sin botón UI superior; usar GLOBAL_ACTION_BACK',
    );
  }

  /// Calcula un swipe seguro eligiendo el contenedor vertical u horizontal adecuado.
  PlannedScrollAction planScroll(
    LabeledScreenSnapshot snapshot, {
    required String direction,
  }) {
    final dir = direction.toLowerCase().trim();
    final isHorizontal = dir == 'left' || dir == 'right';
    final preferredRole = isHorizontal
        ? UiComponentRole.scrollHorizontal
        : UiComponentRole.scrollVertical;

    final target = snapshot.bestOf(preferredRole, minConfidence: 0.55) ??
        snapshot.bestOf(UiComponentRole.scrollVertical, minConfidence: 0.55);

    final vp = snapshot.viewport;
    final safeLeft = (vp.width * 0.12).round();
    final safeRight = (vp.width * 0.88).round();
    final safeTop = (vp.height * 0.15).round();
    final safeBottom = (vp.height * 0.84).round();

    final area = target != null
        ? <int>[
            math.max(target.bounds[0], safeLeft),
            math.max(target.bounds[1], safeTop),
            math.min(target.bounds[2], safeRight),
            math.min(target.bounds[3], safeBottom),
          ]
        : <int>[safeLeft, safeTop, safeRight, safeBottom];

    final l = area[0];
    final t = area[1];
    final r = area[2] > l + 20 ? area[2] : safeRight;
    final b = area[3] > t + 40 ? area[3] : safeBottom;
    final cx = ((l + r) / 2).round();
    final cy = ((t + b) / 2).round();
    final w = r - l;
    final h = b - t;
    final reason = target != null
        ? 'Contenedor ${preferredRole.tag} (${(target.confidence * 100).round()}%)'
        : 'Viewport seguro con márgenes anti-gesto Android';

    switch (dir) {
      case 'down':
        return PlannedScrollAction(
          startX: cx,
          startY: (t + h * 0.24).round(),
          endX: cx,
          endY: (t + h * 0.76).round(),
          durationMs: 320,
          reason: reason,
        );
      case 'left':
        return PlannedScrollAction(
          startX: (l + w * 0.82).round(),
          startY: cy,
          endX: (l + w * 0.18).round(),
          endY: cy,
          durationMs: 280,
          reason: reason,
        );
      case 'right':
        return PlannedScrollAction(
          startX: (l + w * 0.18).round(),
          startY: cy,
          endX: (l + w * 0.82).round(),
          endY: cy,
          durationMs: 280,
          reason: reason,
        );
      case 'up':
      default:
        return PlannedScrollAction(
          startX: cx,
          startY: (t + h * 0.76).round(),
          endX: cx,
          endY: (t + h * 0.24).round(),
          durationMs: 320,
          reason: reason,
        );
    }
  }

  /// Selecciona el campo de entrada exacto según intención y bloquea contraseñas.
  LabeledUiComponent? planSafeInputTarget(
    LabeledScreenSnapshot snapshot, {
    required bool forSearch,
  }) {
    final role = forSearch
        ? UiComponentRole.searchBar
        : UiComponentRole.messageComposer;
    final target = snapshot.bestOf(role, minConfidence: 0.55);
    if (target != null && !target.node.password) return target;
    return null;
  }

  /// Devuelve el botón de permiso/aceptación más confiable si hay diálogo activo.
  LabeledUiComponent? planConfirmOrAllow(LabeledScreenSnapshot snapshot) =>
      snapshot.bestOf(UiComponentRole.confirmButton, minConfidence: 0.70);
}
