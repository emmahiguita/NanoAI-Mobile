part of 'browser_privacy_shield_notifier.dart';

/// Claves y helpers de persistencia para preferencias de privacidad y ahorro real.
abstract final class _ShieldPrefsStorage {
  static const shield = 'nano_browser_shield_enabled';
  static const level = 'nano_browser_shield_level';
  static const https = 'nano_browser_https_upgrade';
  static const cookies = 'nano_browser_block_3p_cookies';
  static const cookieExceptions = 'nano_browser_cookie_exceptions';
  static const cookieBanners = 'nano_browser_block_cookie_banners';
  static const fingerprint = 'nano_browser_anti_fingerprint';
  static const dataSaver = 'nano_browser_data_saver';
  static const audioOnlyMusic = 'nano_browser_audio_only_music';
  static const blockImages = 'nano_browser_block_images';
  static const allowlist = 'nano_browser_shield_allowlist';
  static const totalBlocked = 'nano_browser_shield_total_blocked';

  /// Restaura el estado inicial desde [SharedPreferences] conservando bloqueos en vuelo.
  static ({int initialBlocked, BrowserPrivacyShieldState restored}) restore(
    SharedPreferences prefs,
    BrowserPrivacyShieldState current,
    int blockedSinceStart,
  ) {
    final initialTotal = prefs.getInt(totalBlocked) ?? 0;
    final savedExceptions = prefs.getStringList(cookieExceptions) ?? const [];
    final savedAllowlist = prefs.getStringList(allowlist) ?? const [];
    final restored = current.copyWith(
      shieldEnabled: prefs.getBool(shield) ?? true,
      shieldLevel: BrowserShieldLevel.fromStorage(prefs.getString(level)),
      httpsUpgradeEnabled: prefs.getBool(https) ?? true,
      blockThirdPartyCookies: prefs.getBool(cookies) ?? true,
      antiFingerprintingEnabled: prefs.getBool(fingerprint) ?? true,
      blockCookieBanners: prefs.getBool(cookieBanners) ?? true,
      dataSaverEnabled: prefs.getBool(dataSaver) ?? false,
      audioOnlyMusicEnabled: prefs.getBool(audioOnlyMusic) ?? false,
      blockImagesOnCellular: prefs.getBool(blockImages) ?? false,
      allowlistedHosts: savedAllowlist
          .map(BrowserPrivacyShieldNotifier.normalizeHost)
          .where((e) => e.isNotEmpty)
          .toSet(),
      cookieExceptionHosts: savedExceptions
          .map(BrowserPrivacyShieldNotifier.normalizeHost)
          .where((e) => e.isNotEmpty)
          .toSet(),
      totalBlocked: initialTotal + blockedSinceStart,
    );
    return (initialBlocked: initialTotal, restored: restored);
  }

  /// Persiste nivel de escudo junto con sus políticas coherentes asociadas.
  static Future<void> writeLevelPolicy(
    Future<SharedPreferences> prefsFuture,
    BrowserShieldLevel shieldLevel,
    bool blockCookies,
    bool antiFp,
  ) async {
    final prefs = await prefsFuture;
    await prefs.setString(level, shieldLevel.name);
    await prefs.setBool(cookies, blockCookies);
    await prefs.setBool(fingerprint, antiFp);
  }

  static Future<void> writeTotalBlocked(
    Future<void> loaded,
    Future<SharedPreferences> prefsFuture,
    int Function() computeTotal,
  ) async {
    await loaded;
    await (await prefsFuture).setInt(totalBlocked, computeTotal());
  }
}
