import '../domain/browser_privacy_shield_rules.dart';

/// Estado inmutable de protección, ahorro de datos y escudos de privacidad de Nano Browser.
///
/// QUÉ HACE:
/// - Almacena preferencias globales de bloqueo de anuncios/rastreadores (estilo Brave Shields).
/// - Controla el modo Ahorro Extremo de Datos (caché prioritaria, supresión de pre-cargas y bloqueo opcional de imágenes).
/// - Administra excepciones por dominio (allowlist) y métricas en tiempo real por pestaña.
///
/// CÓMO SE CONECTA:
/// - Gobernado por `BrowserPrivacyShieldNotifier`.
/// - Leído reactivamente por `BrowserWebViewSurface`, `BrowserWebViewSettingsFactory` y la interfaz de usuario.
///
/// POR QUÉ:
/// - Cumple con Single Responsibility Principle (SRP) y mantiene el tamaño de archivo < 199 líneas.
class BrowserPrivacyShieldState {
  final bool shieldEnabled;
  final bool httpsUpgradeEnabled;
  final bool blockThirdPartyCookies;
  final bool antiFingerprintingEnabled;
  final bool dataSaverEnabled;
  final bool blockImagesOnCellular;
  final Set<String> allowlistedHosts;
  final Set<String> httpFallbackHosts;
  final int totalBlocked;
  final Map<String, int> blockedByTab;

  const BrowserPrivacyShieldState({
    this.shieldEnabled = true,
    this.httpsUpgradeEnabled = true,
    this.blockThirdPartyCookies = true,
    this.antiFingerprintingEnabled = true,
    this.dataSaverEnabled = false,
    this.blockImagesOnCellular = false,
    this.allowlistedHosts = const {},
    this.httpFallbackHosts = const {},
    this.totalBlocked = 0,
    this.blockedByTab = const {},
  });

  /// Determina si los escudos de privacidad están activos para una URL específica.
  /// Si el usuario desmarcó el escudo para este sitio, retorna false.
  bool isEffectiveForUrl(String? rawUrl) {
    if (!shieldEnabled) return false;
    if (rawUrl == null || rawUrl.isEmpty) return true;
    final host = Uri.tryParse(rawUrl)?.host ?? rawUrl;
    return !BrowserPrivacyShieldRules.isSiteAllowlisted(host, allowlistedHosts);
  }

  /// Retorna la cantidad de rastreadores y anuncios interceptados en la pestaña actual.
  int blockedForTab(String tabId) => blockedByTab[tabId] ?? 0;

  BrowserPrivacyShieldState copyWith({
    bool? shieldEnabled,
    bool? httpsUpgradeEnabled,
    bool? blockThirdPartyCookies,
    bool? antiFingerprintingEnabled,
    bool? dataSaverEnabled,
    bool? blockImagesOnCellular,
    Set<String>? allowlistedHosts,
    Set<String>? httpFallbackHosts,
    int? totalBlocked,
    Map<String, int>? blockedByTab,
  }) {
    return BrowserPrivacyShieldState(
      shieldEnabled: shieldEnabled ?? this.shieldEnabled,
      httpsUpgradeEnabled: httpsUpgradeEnabled ?? this.httpsUpgradeEnabled,
      blockThirdPartyCookies:
          blockThirdPartyCookies ?? this.blockThirdPartyCookies,
      antiFingerprintingEnabled:
          antiFingerprintingEnabled ?? this.antiFingerprintingEnabled,
      dataSaverEnabled: dataSaverEnabled ?? this.dataSaverEnabled,
      blockImagesOnCellular:
          blockImagesOnCellular ?? this.blockImagesOnCellular,
      allowlistedHosts: allowlistedHosts ?? this.allowlistedHosts,
      httpFallbackHosts: httpFallbackHosts ?? this.httpFallbackHosts,
      totalBlocked: totalBlocked ?? this.totalBlocked,
      blockedByTab: blockedByTab ?? this.blockedByTab,
    );
  }
}
