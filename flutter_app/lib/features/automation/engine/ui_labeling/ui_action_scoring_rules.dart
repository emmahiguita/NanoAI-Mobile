import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';

/// QUÉ HACE: Reglas de puntuación para botones de acción y navegación en pantalla
///   (Enviar, Atrás, Borrar búsqueda, Adjuntar, Micrófono y Pestañas inferiores).
/// CÓMO FUNCIONA: Combina `resource-id`, `contentDescription` normalizada y zona
///   relativa del viewport, funcionando en apps con IDs (WhatsApp) y sin IDs (Telegram).
/// POR QUÉ EXISTE: Aplica SRP separando controles interactivos de campos editables
///   y aporta contexto espacial (pasada 1) para confirmar barras de búsqueda y chat.

/// Detecta el botón de enviar mensaje (normalmente alineado a la derecha del composer).
final class SendButtonRule implements UiNodeScoringRule {
  const SendButtonRule();

  static final _idRe = RegExp(r'(:id/send$|media_composer_send|btn_send|send_button)', caseSensitive: false);
  static final _lblRe = RegExp(r'^(enviar|send|enviar mensaje|send message)$', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    var pts = 0.0;
    final signals = <String>[];
    if (_idRe.hasMatch(node.id)) {
      pts += 0.65;
      signals.add('send_id');
    }
    if (_lblRe.hasMatch(node.desc.trim()) || _lblRe.hasMatch(node.text.trim())) {
      pts += 0.45;
      signals.add('send_label');
    }
    if (context.viewport.relX(node.bounds) >= 0.70 && context.viewport.relTop(node.bounds) >= 0.35) {
      pts += 0.20;
      signals.add('bottom_right');
    }
    return pts >= 0.55
        ? UiRoleScore(role: UiComponentRole.sendButton, confidence: pts.clamp(0.55, 0.99), signals: signals)
        : null;
  }
}

/// Detecta el botón de retroceso superior izquierdo ("Atrás", "Navegar hacia arriba").
final class BackButtonRule implements UiNodeScoringRule {
  const BackButtonRule();

  static final _idRe = RegExp(r'(whatsapp_toolbar_home|wds_toolbar_nav_button|toolbar_back|nav_back)', caseSensitive: false);
  static const _labels = <String>{
    'atrás', 'atras', 'volver atrás', 'volver atras',
    'navegar hacia arriba', 'navigate up', 'back', 'go back',
  };

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    if (context.viewport.relTop(node.bounds) > 0.18) return null;
    var pts = 0.0;
    final signals = <String>[];
    if (_idRe.hasMatch(node.id)) {
      pts += 0.70;
      signals.add('back_id');
    }
    if (_labels.contains(node.desc.toLowerCase().trim())) {
      pts += 0.55;
      signals.add('back_desc');
    }
    if (context.viewport.relX(node.bounds) <= 0.25) {
      pts += 0.20;
      signals.add('top_left');
    }
    return pts >= 0.65
        ? UiRoleScore(role: UiComponentRole.backButton, confidence: pts.clamp(0.65, 0.99), signals: signals)
        : null;
  }
}

/// Detecta el botón de limpiar consulta ("Borrar consulta" / "Clear query") junto al buscador.
final class ClearButtonRule implements UiNodeScoringRule {
  const ClearButtonRule();

  static const _labels = <String>{'borrar consulta', 'clear query', 'borrar', 'limpiar', 'clear'};

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || context.viewport.relTop(node.bounds) > 0.22) return null;
    final desc = node.desc.toLowerCase().trim();
    if (!_labels.contains(desc) && !node.id.toLowerCase().contains('search_close')) return null;
    return const UiRoleScore(
      role: UiComponentRole.clearButton,
      confidence: 0.88,
      signals: ['clear_query_top'],
    );
  }
}

/// Detecta botón de nota de voz / micrófono junto al composer inferior.
final class VoiceRecordButtonRule implements UiNodeScoringRule {
  const VoiceRecordButtonRule();

  static final _lblRe = RegExp(r'\b(mensaje de voz|nota de voz|voice message|record voice|micr[oó]fono)\b', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || context.viewport.relTop(node.bounds) < 0.40) return null;
    if (!node.id.toLowerCase().contains('voice_note') && !_lblRe.hasMatch(node.combinedLabel)) {
      return null;
    }
    return const UiRoleScore(
      role: UiComponentRole.voiceRecordButton,
      confidence: 0.85,
      signals: ['voice_btn_bottom'],
    );
  }
}

/// Detecta pestañas de navegación inferior (Chats, Estados, Llamadas, Inicio, Perfil).
final class NavigationTabRule implements UiNodeScoringRule {
  const NavigationTabRule();

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || context.viewport.relY(node.bounds) < 0.84) return null;
    if (!node.clickable && !node.selected) return null;
    if (node.primaryLabel.isEmpty || node.primaryLabel.length > 24) return null;
    return UiRoleScore(
      role: UiComponentRole.navigationTab,
      confidence: node.selected ? 0.90 : 0.78,
      signals: [if (node.selected) 'selected_tab', 'bottom_nav_zone'],
    );
  }
}
