import 'ui_viewport_models.dart';

export 'ui_viewport_models.dart';

/// QUÉ HACE: Define la taxonomía semántica completa de componentes UI Android
///   (mensajería, navegadores web, ajustes del sistema, controles y seguridad).
/// CÓMO FUNCIONA: Expone roles tipados con tags de prompt y helpers de consulta
///   sobre `LabeledScreenSnapshot`, incluyendo estado `[ON]/[OFF]` para switches.
/// POR QUÉ EXISTE: Aplica Single Responsibility (SRP) y da un vocabulario único
///   a todo el motor de automatización sin cadenas sueltas ni ambigüedad.
enum UiComponentRole {
  passwordInput('PASSWORD_LOCKED'),
  dangerousAction('DANGEROUS_ACTION_GUARD'),
  browserUrlBar('BROWSER_URL_BAR'),
  browserTabSwitcher('BROWSER_TABS'),
  cookieConsentButton('COOKIE_CONSENT'),
  searchBar('SEARCH_BAR'),
  messageComposer('MESSAGE_COMPOSER'),
  textInput('TEXT_INPUT'),
  sendButton('SEND_BUTTON'),
  backButton('BACK_BUTTON'),
  closeButton('CLOSE_BUTTON'),
  confirmButton('CONFIRM_BUTTON'),
  clearButton('CLEAR_BUTTON'),
  toggleSwitch('TOGGLE_SWITCH'),
  checkboxOrRadio('CHECKBOX_RADIO'),
  sliderControl('SLIDER_CONTROL'),
  floatingActionButton('FAB'),
  menuOverflow('MENU_OVERFLOW'),
  mediaControl('MEDIA_CONTROL'),
  attachButton('ATTACH_BUTTON'),
  voiceRecordButton('VOICE_BUTTON'),
  navigationTab('NAV_TAB'),
  scrollVertical('SCROLL_VERTICAL'),
  scrollHorizontal('SCROLL_HORIZONTAL'),
  headerTitle('HEADER_TITLE'),
  primaryAction('PRIMARY_ACTION'),
  listItem('LIST_ITEM'),
  unknown('UNKNOWN');

  const UiComponentRole(this.tag);
  final String tag;
}

/// Componente UI etiquetado con rol, confianza, zona y señales de evidencia.
final class LabeledUiComponent {
  const LabeledUiComponent({
    required this.role,
    required this.confidence,
    required this.zone,
    required this.node,
    required this.signals,
  });

  final UiComponentRole role;
  final double confidence;
  final UiScreenZone zone;
  final NormalizedUiNode node;
  final List<String> signals;

  List<int> get bounds => node.bounds;

  String toPromptTag() {
    final pct = (confidence * 100).round();
    final lbl = node.primaryLabel.isEmpty ? node.id : node.primaryLabel;
    final state = node.checkable ? (node.checked ? ' [ON]' : ' [OFF]') : '';
    return '[${role.tag} $pct%$state] "$lbl" bounds=${node.bounds}';
  }
}

/// Instantánea completa de pantalla con todos los componentes clasificados.
final class LabeledScreenSnapshot {
  const LabeledScreenSnapshot({
    required this.viewport,
    required this.components,
    this.allNodes = const [],
  });

  final UiViewportMetrics viewport;
  final List<LabeledUiComponent> components;
  final List<NormalizedUiNode> allNodes;

  /// Devuelve el componente con mayor confianza para un rol dado (o null).
  LabeledUiComponent? bestOf(UiComponentRole role, {double minConfidence = 0.55}) {
    LabeledUiComponent? best;
    for (final c in components) {
      if (c.role != role || c.confidence < minConfidence) continue;
      if (best == null || c.confidence > best.confidence) best = c;
    }
    return best;
  }

  List<LabeledUiComponent> allOf(UiComponentRole role, {double minConfidence = 0.50}) =>
      components.where((c) => c.role == role && c.confidence >= minConfidence).toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));

  bool get hasActiveChatComposer => bestOf(UiComponentRole.messageComposer) != null;

  bool get hasActiveSearchBar {
    final search = bestOf(UiComponentRole.searchBar);
    if (search != null && search.node.isEditableLike) return true;
    return bestOf(UiComponentRole.clearButton) != null;
  }

  /// Resumen compacto pre-etiquetado listo para prompts del agente sin ruido.
  String toAgentPromptSummary({int maxItems = 24}) {
    final relevant = components
        .where((c) => c.role != UiComponentRole.unknown && c.confidence >= 0.55)
        .toList()
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    return relevant.take(maxItems).map((c) => c.toPromptTag()).join('\n');
  }
}
