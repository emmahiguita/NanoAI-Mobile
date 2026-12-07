import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';

/// QUÉ HACE: Reglas de puntuación especializadas para navegadores web móviles
///   (Chrome, Edge, Brave, Samsung Internet, Firefox): barra URL, pestañas y cookies.
/// CÓMO FUNCIONA: Distingue la barra de direcciones del navegador (`BROWSER_URL_BAR`)
///   de un buscador interno de página web y detecta banners de cookies y pestañas.
/// POR QUÉ EXISTE: Aplica SRP para evitar escribir URLs en buscadores web internos
///   o quedar bloqueado por popups de cookies al navegar en móvil.

/// Detecta la barra de direcciones/Omnibox del navegador móvil (zona superior).
final class BrowserUrlBarRule implements UiNodeScoringRule {
  const BrowserUrlBarRule();

  static final _urlIdRe = RegExp(
    r'(url_bar|location_bar|omnibox|mozac_browser_toolbar_url|address_bar)',
    caseSensitive: false,
  );
  static final _urlHintRe = RegExp(
    r'(buscar o escribir|search or type|web address|direcci[oó]n web|https?://)',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.password || context.viewport.relTop(node.bounds) > 0.22) return null;
    if (!node.isEditableLike && !node.clickable) return null;

    var pts = 0.0;
    final signals = <String>[];
    if (_urlIdRe.hasMatch(node.id)) {
      pts += 0.72;
      signals.add('browser_url_id');
    }
    if (_urlHintRe.hasMatch(node.combinedLabel)) {
      pts += 0.40;
      signals.add('browser_url_hint');
    }
    if (pts < 0.65) return null;
    return UiRoleScore(
      role: UiComponentRole.browserUrlBar,
      confidence: pts.clamp(0.65, 0.99),
      signals: signals,
    );
  }
}

/// Detecta el botón de selector de pestañas en navegadores móviles.
final class BrowserTabSwitcherRule implements UiNodeScoringRule {
  const BrowserTabSwitcherRule();

  static final _idRe = RegExp(r'(tab_switcher|tab_counter|tabs_button)', caseSensitive: false);
  static final _lblRe = RegExp(
    r'\b(cambiar de pesta[nñ]a|pesta[nñ]as|switch tabs|open tabs|nueva pesta[nñ]a|new tab)\b',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    var pts = 0.0;
    final signals = <String>[];
    if (_idRe.hasMatch(node.id)) {
      pts += 0.65;
      signals.add('tab_switcher_id');
    }
    if (_lblRe.hasMatch(node.combinedLabel)) {
      pts += 0.45;
      signals.add('tab_switcher_label');
    }
    return pts >= 0.60
        ? UiRoleScore(role: UiComponentRole.browserTabSwitcher, confidence: pts.clamp(0.60, 0.96), signals: signals)
        : null;
  }
}

/// Detecta botones de consentimiento o rechazo de banners de cookies en web móvil.
final class CookieConsentRule implements UiNodeScoringRule {
  const CookieConsentRule();

  static final _cookieRe = RegExp(
    r'\b(aceptar todas|aceptar todo|aceptar cookies|accept all|accept cookies|rechazar todo|reject all|solo esenciales|allow all cookies)\b',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.isEditableLike || !node.clickable) return null;
    if (!_cookieRe.hasMatch(node.combinedLabel) &&
        !node.id.toLowerCase().contains('cookie')) {
      return null;
    }
    return const UiRoleScore(
      role: UiComponentRole.cookieConsentButton,
      confidence: 0.90,
      signals: ['cookie_consent_banner'],
    );
  }
}
