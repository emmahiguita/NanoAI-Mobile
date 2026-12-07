import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';

/// QUÉ HACE: Reglas de puntuación para cerrar modales/anuncios, confirmar diálogos
///   o permisos del sistema y distinguir contenedores de scroll vertical vs horizontal.
/// CÓMO FUNCIONA: Evalúa clases nativas (`RecyclerView`, `HorizontalScrollView`,
///   `ViewPager`), relación de aspecto y etiquetas normalizadas en español/inglés.
/// POR QUÉ EXISTE: Evita errores clásicos de automatización como hacer swipe vertical
///   sobre un carrusel de filtros o quedarse atrapado en un diálogo de permisos.

/// Detecta botones para cerrar diálogos, hojas modales o avisos ("Cerrar", "Omitir", "X").
final class CloseButtonRule implements UiNodeScoringRule {
  const CloseButtonRule();

  static final _idRe = RegExp(r'(close|dismiss|cancel|skip|btn_no|negative)', caseSensitive: false);
  static const _labels = <String>{
    'cerrar', 'close', 'descartar', 'dismiss', 'omitir', 'skip',
    'ahora no', 'not now', 'más tarde', 'mas tarde', 'cancelar', 'cancel', '×', '✕',
  };

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    final norm = node.primaryLabel.toLowerCase().trim();
    final desc = node.desc.toLowerCase().trim();
    var pts = 0.0;
    final signals = <String>[];

    if (_labels.contains(norm) || _labels.contains(desc)) {
      pts += 0.65;
      signals.add('close_label');
    }
    if (_idRe.hasMatch(node.id)) {
      pts += 0.35;
      signals.add('close_id');
    }
    if (pts < 0.60) return null;
    return UiRoleScore(
      role: UiComponentRole.closeButton,
      confidence: pts.clamp(0.60, 0.96),
      signals: signals,
    );
  }
}

/// Detecta botones de confirmación o permiso del sistema ("Permitir", "Aceptar", "OK").
final class ConfirmButtonRule implements UiNodeScoringRule {
  const ConfirmButtonRule();

  static final _idRe = RegExp(
    r'(permission_allow|button1|positive|btn_accept|btn_confirm|continue|next_btn)',
    caseSensitive: false,
  );
  static const _labels = <String>{
    'permitir', 'allow', 'mientras la app está en uso', 'while using the app',
    'aceptar', 'accept', 'ok', 'continuar', 'continue', 'siguiente', 'next',
    'confirmar', 'confirm', 'guardar', 'save',
  };

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    final norm = node.primaryLabel.toLowerCase().trim();
    final desc = node.desc.toLowerCase().trim();
    var pts = 0.0;
    final signals = <String>[];

    if (_labels.contains(norm) || _labels.contains(desc)) {
      pts += 0.65;
      signals.add('confirm_label');
    }
    if (_idRe.hasMatch(node.id)) {
      pts += 0.35;
      signals.add('confirm_id');
    }
    if (pts < 0.60) return null;
    return UiRoleScore(
      role: UiComponentRole.confirmButton,
      confidence: pts.clamp(0.60, 0.98),
      signals: signals,
    );
  }
}

/// Clasifica contenedores `scrollable` en vertical (listas) vs horizontal (carruseles).
final class ScrollContainerRule implements UiNodeScoringRule {
  const ScrollContainerRule();

  static final _horizClassRe = RegExp(r'(horizontalscrollview|viewpager|tablayout)', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (!node.scrollable || node.isEditableLike) return null;
    final relH = context.viewport.relHeight(node.bounds);
    final relW = context.viewport.relWidth(node.bounds);
    if (relW < 0.15 || relH < 0.04) return null;

    final isHoriz = _horizClassRe.hasMatch(node.type) ||
        (relH < 0.20 && node.width > node.height * 2.0);

    if (isHoriz) {
      return UiRoleScore(
        role: UiComponentRole.scrollHorizontal,
        confidence: (0.65 + (relW * 0.25)).clamp(0.65, 0.94),
        signals: ['scrollable', 'horizontal_aspect'],
      );
    }

    // Prioriza listas verticales amplias frente a barras pequeñas.
    final areaWeight = (relH * relW).clamp(0.0, 1.0);
    return UiRoleScore(
      role: UiComponentRole.scrollVertical,
      confidence: (0.58 + (areaWeight * 0.38)).clamp(0.58, 0.98),
      signals: ['scrollable', 'vertical_area_${(relH * 100).round()}pct'],
    );
  }
}
