import '../domain/browser_privacy_shield_rules.dart';

/// Niveles de protección de Nano Shields inspirados en el modelo de 3 niveles de Brave.
enum BrowserShieldLevel {
  standard,
  strict,
  compatibility;

  String get label => switch (this) {
        BrowserShieldLevel.standard => 'Estándar',
        BrowserShieldLevel.strict => 'Estricto',
        BrowserShieldLevel.compatibility => 'Compatibilidad',
      };

  String get description => switch (this) {
        BrowserShieldLevel.standard =>
          'Cookies de terceros bloqueadas (conserva inicios SSO).',
        BrowserShieldLevel.strict =>
          'Bloqueo estricto de cookies de terceros y rastreadores sin excepciones.',
        BrowserShieldLevel.compatibility =>
          'Permite excepciones puntuales de cookies por sitio si una web se rompe.',
      };

  static BrowserShieldLevel fromStorage(String? raw) => switch (raw) {
        'strict' => BrowserShieldLevel.strict,
        'compatibility' => BrowserShieldLevel.compatibility,
        _ => BrowserShieldLevel.standard,
      };
}

/// Estado inmutable de protección, ahorro real de datos y modo música solo audio.
///
/// QUÉ HACE:
/// - Almacena preferencias globales de escudos, `dataSaverEnabled`, `audioOnlyMusicEnabled`
///   y contadores reales de peticiones y bytes evitados durante la sesión.
class BrowserPrivacyShieldState {
  final bool shieldEnabled;
  final BrowserShieldLevel shieldLevel;
  final bool httpsUpgradeEnabled;
  final bool blockThirdPartyCookies;
  final bool antiFingerprintingEnabled;
  final bool blockCookieBanners;
  final bool dataSaverEnabled;
  final bool audioOnlyMusicEnabled;
  final bool blockImagesOnCellular;
  final Set<String> allowlistedHosts;
  final Set<String> cookieExceptionHosts;
  final Set<String> httpFallbackHosts;
  final int totalBlocked;
  final int dataSaverBlockedCount;
  final Map<String, int> blockedByTab;

  const BrowserPrivacyShieldState({
    this.shieldEnabled = true,
    this.shieldLevel = BrowserShieldLevel.standard,
    this.httpsUpgradeEnabled = true,
    this.blockThirdPartyCookies = true,
    this.antiFingerprintingEnabled = true,
    this.blockCookieBanners = true,
    this.dataSaverEnabled = false,
    this.audioOnlyMusicEnabled = false,
    this.blockImagesOnCellular = false,
    this.allowlistedHosts = const {},
    this.cookieExceptionHosts = const {},
    this.httpFallbackHosts = const {},
    this.totalBlocked = 0,
    this.dataSaverBlockedCount = 0,
    this.blockedByTab = const {},
  });

  /// Determina en O(1) si los escudos están activos evitando parsear [rawUrl] cuando no hay excepciones.
  bool isEffectiveForUrl(String? rawUrl) {
    if (!shieldEnabled) return false;
    if (allowlistedHosts.isEmpty || rawUrl == null || rawUrl.isEmpty) {
      return true;
    }
    final host = Uri.tryParse(rawUrl)?.host ?? rawUrl;
    return !BrowserPrivacyShieldRules.isSiteAllowlisted(host, allowlistedHosts);
  }

  /// Indica si un dominio tiene excepción de cookies de terceros en modo Compatibilidad.
  bool hasCookieException(String rawHost) {
    final normalized = rawHost.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    return normalized.isNotEmpty && cookieExceptionHosts.contains(normalized);
  }

  /// Retorna la cantidad de rastreadores y anuncios interceptados en la pestaña actual.
  int blockedForTab(String tabId) => blockedByTab[tabId] ?? 0;

  BrowserPrivacyShieldState copyWith({
    bool? shieldEnabled,
    BrowserShieldLevel? shieldLevel,
    bool? httpsUpgradeEnabled,
    bool? blockThirdPartyCookies,
    bool? antiFingerprintingEnabled,
    bool? blockCookieBanners,
    bool? dataSaverEnabled,
    bool? audioOnlyMusicEnabled,
    bool? blockImagesOnCellular,
    Set<String>? allowlistedHosts,
    Set<String>? cookieExceptionHosts,
    Set<String>? httpFallbackHosts,
    int? totalBlocked,
    int? dataSaverBlockedCount,
    Map<String, int>? blockedByTab,
  }) {
    return BrowserPrivacyShieldState(
      shieldEnabled: shieldEnabled ?? this.shieldEnabled,
      shieldLevel: shieldLevel ?? this.shieldLevel,
      httpsUpgradeEnabled: httpsUpgradeEnabled ?? this.httpsUpgradeEnabled,
      blockThirdPartyCookies:
          blockThirdPartyCookies ?? this.blockThirdPartyCookies,
      antiFingerprintingEnabled:
          antiFingerprintingEnabled ?? this.antiFingerprintingEnabled,
      blockCookieBanners: blockCookieBanners ?? this.blockCookieBanners,
      dataSaverEnabled: dataSaverEnabled ?? this.dataSaverEnabled,
      audioOnlyMusicEnabled:
          audioOnlyMusicEnabled ?? this.audioOnlyMusicEnabled,
      blockImagesOnCellular:
          blockImagesOnCellular ?? this.blockImagesOnCellular,
      allowlistedHosts: allowlistedHosts ?? this.allowlistedHosts,
      cookieExceptionHosts: cookieExceptionHosts ?? this.cookieExceptionHosts,
      httpFallbackHosts: httpFallbackHosts ?? this.httpFallbackHosts,
      totalBlocked: totalBlocked ?? this.totalBlocked,
      dataSaverBlockedCount:
          dataSaverBlockedCount ?? this.dataSaverBlockedCount,
      blockedByTab: blockedByTab ?? this.blockedByTab,
    );
  }
}
