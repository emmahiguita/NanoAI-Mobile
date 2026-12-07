import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';

/// QUÉ HACE: Reglas de puntuación para Ajustes de Android (switches ON/OFF,
///   checkbox/radio, sliders), controles comunes (FAB, menú, media) y guardia
///   de acciones destructivas o financieras.
/// CÓMO FUNCIONA: Combina clases nativas (`Switch`, `SeekBar`, `CheckBox`),
///   estado `checkable/checked`, geometría relativa y léxico de riesgo.
/// POR QUÉ EXISTE: Permite automatización idempotente en Ajustes (no apagar algo
///   ya encendido) y bloquea clics peligrosos sin confirmación del usuario.

/// Guardia de seguridad: marca botones destructivos o de pago para exigir confirmación.
final class DangerousActionGuardRule implements UiNodeScoringRule {
  const DangerousActionGuardRule();

  static final _dangerRe = RegExp(
    r'\b(eliminar cuenta|borrar cuenta|delete account|formatear|restablecer de f[aá]brica|factory reset|pagar ahora|pay now|comprar ahora|buy now|transferir|transfer|desinstalar|uninstall)\b',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    if (!_dangerRe.hasMatch(node.combinedLabel)) return null;
    return const UiRoleScore(
      role: UiComponentRole.dangerousAction,
      confidence: 0.99,
      signals: ['destructive_or_financial_guard'],
    );
  }
}

/// Detecta interruptores ON/OFF de Ajustes Android preservando su estado `checked`.
final class ToggleSwitchRule implements UiNodeScoringRule {
  const ToggleSwitchRule();

  static final _clsRe = RegExp(r'(switch|togglebutton|materialswitch)', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike) return null;
    if (!_clsRe.hasMatch(node.type) && !node.id.toLowerCase().contains('switch_widget')) {
      return null;
    }
    return UiRoleScore(
      role: UiComponentRole.toggleSwitch,
      confidence: 0.95,
      signals: ['switch_control', node.checked ? 'state_on' : 'state_off'],
    );
  }
}

/// Detecta casillas de verificación y botones de radio con estado `checked`.
final class CheckboxRadioRule implements UiNodeScoringRule {
  const CheckboxRadioRule();

  static final _clsRe = RegExp(r'(checkbox|radiobutton|checkedtextview)', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike) return null;
    if (!_clsRe.hasMatch(node.type)) return null;
    return UiRoleScore(
      role: UiComponentRole.checkboxOrRadio,
      confidence: 0.92,
      signals: ['checkable_option', node.checked ? 'checked' : 'unchecked'],
    );
  }
}

/// Detecta barras deslizables (brillo, volumen, tamaño de texto).
final class SliderControlRule implements UiNodeScoringRule {
  const SliderControlRule();

  static final _clsRe = RegExp(r'(seekbar|slider)', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !_clsRe.hasMatch(node.type)) return null;
    return const UiRoleScore(
      role: UiComponentRole.sliderControl,
      confidence: 0.94,
      signals: ['seekbar_or_slider'],
    );
  }
}

/// Detecta el botón flotante principal (FAB) inferior derecho (Redactar, Nuevo chat).
final class FloatingActionButtonRule implements UiNodeScoringRule {
  const FloatingActionButtonRule();

  static final _idRe = RegExp(r'(:id/fab$|floating_action|compose_button|new_chat)', caseSensitive: false);
  static final _lblRe = RegExp(r'\b(redactar|nuevo chat|new chat|compose|crear|agregar nuevo)\b', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    if (context.viewport.relY(node.bounds) < 0.65 || context.viewport.relX(node.bounds) < 0.65) {
      return null;
    }
    if (!_idRe.hasMatch(node.id) && !_lblRe.hasMatch(node.combinedLabel)) return null;
    return const UiRoleScore(
      role: UiComponentRole.floatingActionButton,
      confidence: 0.88,
      signals: ['fab_bottom_right'],
    );
  }
}

/// Detecta el menú de 3 puntos superior ("Más opciones" / "More options").
final class MenuOverflowRule implements UiNodeScoringRule {
  const MenuOverflowRule();

  static const _labels = <String>{'más opciones', 'mas opciones', 'more options', 'menú', 'menu'};

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable || context.viewport.relTop(node.bounds) > 0.18) {
      return null;
    }
    final desc = node.desc.toLowerCase().trim();
    if (!_labels.contains(desc) && !node.id.toLowerCase().contains('menu_button')) return null;
    return const UiRoleScore(
      role: UiComponentRole.menuOverflow,
      confidence: 0.86,
      signals: ['overflow_menu_top'],
    );
  }
}

/// Detecta controles de reproducción multimedia (Play, Pausa, Siguiente, Silenciar).
final class MediaControlRule implements UiNodeScoringRule {
  const MediaControlRule();

  static final _lblRe = RegExp(r'^(reproducir|pausar|play|pause|siguiente|next|anterior|previous|silenciar|mute)$', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    if (!_lblRe.hasMatch(node.desc.trim()) && !_lblRe.hasMatch(node.text.trim())) return null;
    return const UiRoleScore(
      role: UiComponentRole.mediaControl,
      confidence: 0.84,
      signals: ['media_transport_control'],
    );
  }
}
