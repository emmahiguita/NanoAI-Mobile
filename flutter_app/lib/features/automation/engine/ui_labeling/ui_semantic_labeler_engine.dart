import '../voice/orchestration/voice_ui_input_helper.dart';
import 'ui_action_scoring_rules.dart';
import 'ui_browser_rules.dart';
import 'ui_editable_scoring_rules.dart';
import 'ui_navigation_scoring_rules.dart';
import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';
import 'ui_settings_and_safety_rules.dart';

export 'ui_semantic_contracts.dart';
export 'ui_semantic_models.dart';

/// QUÉ HACE: Motor profesional de etiquetado semántico automático de pantallas
///   Android (mensajería, navegadores web, ajustes, controles y seguridad).
/// CÓMO FUNCIONA: Normaliza todos los nodos visibles, calcula el viewport real y
///   ejecuta dos pasadas (1: controles auxiliares + seguridad; 2: campos de entrada
///   con refuerzo espacial) priorizando siempre `passwordInput` y `dangerousAction`.
/// POR QUÉ EXISTE: Centraliza la clasificación de UI con SOLID (OCP + DIP) para
///   automatizar cualquier app Android sin confusión entre componentes.
final class DefaultUiSemanticLabeler implements UiSemanticLabeler {
  const DefaultUiSemanticLabeler({
    this.auxRules = const [
      DangerousActionGuardRule(),
      SendButtonRule(),
      BackButtonRule(),
      CloseButtonRule(),
      ConfirmButtonRule(),
      ClearButtonRule(),
      CookieConsentRule(),
      BrowserTabSwitcherRule(),
      ToggleSwitchRule(),
      CheckboxRadioRule(),
      SliderControlRule(),
      FloatingActionButtonRule(),
      MenuOverflowRule(),
      MediaControlRule(),
      VoiceRecordButtonRule(),
      NavigationTabRule(),
      ScrollContainerRule(),
    ],
    this.inputRules = const [
      PasswordInputRule(),
      BrowserUrlBarRule(),
      SearchBarRule(),
      MessageComposerRule(),
      GenericTextInputRule(),
    ],
  });

  final List<UiNodeScoringRule> auxRules;
  final List<UiNodeScoringRule> inputRules;

  @override
  LabeledScreenSnapshot labelScreen(List<dynamic> rawNodes) {
    final normalized = _normalizeAll(rawNodes);
    final viewport = UiViewportMetrics.fromBounds(normalized.map((n) => n.bounds));

    // Pasada 1: clasificar controles auxiliares, ajustes y guardias de seguridad.
    final baseContext = UiLabelingContext(viewport: viewport);
    final auxByIndex = <int, LabeledUiComponent>{};
    for (final node in normalized) {
      final bestAux = _bestScore(node, baseContext, auxRules);
      if (bestAux != null) {
        auxByIndex[node.index] = LabeledUiComponent(
          role: bestAux.role,
          confidence: bestAux.confidence,
          zone: viewport.zoneOf(node.bounds),
          node: node,
          signals: bestAux.signals,
        );
      }
    }

    // Pasada 2: clasificar campos editables y URL/búsqueda usando contexto vecino.
    final enrichedContext = UiLabelingContext(
      viewport: viewport,
      auxComponents: auxByIndex.values.toList(),
    );
    final labeled = <LabeledUiComponent>[];
    for (final node in normalized) {
      final bestInput = _bestScore(node, enrichedContext, inputRules);
      final aux = auxByIndex[node.index];
      final chosen = _pickWinner(bestInput, aux);
      if (chosen != null) {
        labeled.add(LabeledUiComponent(
          role: chosen.role,
          confidence: chosen.confidence,
          zone: viewport.zoneOf(node.bounds),
          node: node,
          signals: chosen.signals,
        ));
      }
    }

    return LabeledScreenSnapshot(
      viewport: viewport,
      components: labeled,
      allNodes: normalized,
    );
  }

  UiRoleScore? _bestScore(
    NormalizedUiNode node,
    UiLabelingContext context,
    List<UiNodeScoringRule> rules,
  ) {
    UiRoleScore? best;
    for (final rule in rules) {
      final candidate = rule.score(node, context);
      if (candidate == null) continue;
      if (best == null || candidate.confidence > best.confidence) {
        best = candidate;
      }
    }
    return best;
  }

  UiRoleScore? _pickWinner(UiRoleScore? input, LabeledUiComponent? aux) {
    if (input != null && input.role == UiComponentRole.passwordInput) return input;
    if (aux != null && aux.role == UiComponentRole.dangerousAction) {
      return UiRoleScore(role: aux.role, confidence: aux.confidence, signals: aux.signals);
    }
    if (input == null && aux == null) return null;
    if (input == null) {
      return UiRoleScore(role: aux!.role, confidence: aux.confidence, signals: aux.signals);
    }
    if (aux == null) return input;
    return input.confidence >= aux.confidence
        ? input
        : UiRoleScore(role: aux.role, confidence: aux.confidence, signals: aux.signals);
  }

  List<NormalizedUiNode> _normalizeAll(List<dynamic> rawNodes) {
    final result = <NormalizedUiNode>[];
    for (var i = 0; i < rawNodes.length; i++) {
      final raw = rawNodes[i];
      if (raw is! Map) continue;
      if (raw['visible'] == false || raw['enabled'] == false) continue;
      final bounds = VoiceUiInputHelper.parseBounds(raw['bounds']);
      if (bounds == null || bounds[2] <= bounds[0] || bounds[3] <= bounds[1]) {
        continue;
      }
      result.add(NormalizedUiNode(
        index: i,
        id: '${raw['id'] ?? raw['resourceId'] ?? ''}',
        type: '${raw['type'] ?? raw['className'] ?? ''}',
        text: '${raw['text'] ?? ''}',
        desc: '${raw['desc'] ?? raw['description'] ?? ''}',
        hint: '${raw['hint'] ?? ''}',
        bounds: bounds,
        editable: raw['editable'] == true,
        clickable: raw['clickable'] == true,
        scrollable: raw['scrollable'] == true,
        checkable: raw['checkable'] == true,
        checked: raw['checked'] == true,
        focusable: raw['focusable'] == true,
        focused: raw['focused'] == true,
        visible: raw['visible'] != false,
        enabled: raw['enabled'] != false,
        password: raw['password'] == true,
        supportsSetText: raw['supportsSetText'] == true,
        selected: raw['selected'] == true,
      ));
    }
    return result;
  }
}
