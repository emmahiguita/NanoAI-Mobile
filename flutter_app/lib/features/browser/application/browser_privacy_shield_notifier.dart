import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/browser_privacy_shield_state.dart';
import '../infrastructure/browser_webview_settings_factory.dart';

export '../domain/browser_privacy_shield_state.dart';

/// Controlador de estado y persistencia del Escudo de Privacidad de Nano Browser.
///
/// QUÉ HACE:
/// - Gestiona la persistencia de preferencias de seguridad (Brave Shields).
/// - Controla el modo Ahorro Extremo de Datos y bloqueo de imágenes para redes móviles limitadas.
/// - Sincroniza en tiempo real las reglas con las instancias vivas de Chromium WebView.
///
/// CÓMO FUNCIONA:
/// - Lee y escribe en `SharedPreferences` de forma asíncrona pero sin bloquear la UI.
/// - Cuando cambia una preferencia, la aplica inmediatamente al controlador nativo activo.
class BrowserPrivacyShieldNotifier
    extends StateNotifier<BrowserPrivacyShieldState> {
  static const _kShield = 'nano_browser_shield_enabled';
  static const _kHttps = 'nano_browser_https_upgrade';
  static const _kCookies = 'nano_browser_block_3p_cookies';
  static const _kFingerprint = 'nano_browser_anti_fingerprint';
  static const _kDataSaver = 'nano_browser_data_saver';
  static const _kBlockImages = 'nano_browser_block_images';
  static const _kAllowlist = 'nano_browser_shield_allowlist';
  static const _kTotalBlocked = 'nano_browser_shield_total_blocked';

  BrowserPrivacyShieldNotifier() : super(const BrowserPrivacyShieldState()) {
    _load();
  }

  /// Restaura preferencias opcionales; el bloqueo integrado permanece activo
  /// incluso si una versión anterior había guardado una pausa o una excepción.
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = state.copyWith(
      shieldEnabled: true,
      httpsUpgradeEnabled: prefs.getBool(_kHttps) ?? true,
      blockThirdPartyCookies: prefs.getBool(_kCookies) ?? true,
      antiFingerprintingEnabled: prefs.getBool(_kFingerprint) ?? true,
      dataSaverEnabled: prefs.getBool(_kDataSaver) ?? false,
      blockImagesOnCellular: prefs.getBool(_kBlockImages) ?? false,
      allowlistedHosts: const {},
      totalBlocked: prefs.getInt(_kTotalBlocked) ?? 0,
    );
  }

  static String normalizeHost(String rawHost) =>
      rawHost.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');

  Future<void> _saveBool(String key, bool val) async =>
      (await SharedPreferences.getInstance()).setBool(key, val);

  /// Conserva el contrato anterior sin permitir pausar el bloqueo permanente.
  Future<void> setShieldEnabled(bool enabled) async {
    state = state.copyWith(shieldEnabled: true);
    await _saveBool(_kShield, true);
  }

  /// Activa o desactiva el modo de Ahorro Extremo de Datos.
  Future<void> setDataSaverEnabled(bool enabled) async {
    state = state.copyWith(dataSaverEnabled: enabled);
    await _saveBool(_kDataSaver, enabled);
  }

  /// Activa o desactiva el bloqueo de imágenes en redes celulares.
  Future<void> setBlockImagesOnCellular(bool enabled) async {
    state = state.copyWith(blockImagesOnCellular: enabled);
    await _saveBool(_kBlockImages, enabled);
  }

  /// Migra excepciones heredadas a la política de bloqueo siempre activo.
  Future<bool> toggleSiteShield(String rawHost) async {
    state = state.copyWith(allowlistedHosts: const {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAllowlist);
    return true;
  }

  Future<void> setHttpsUpgrade(bool enabled) async {
    state = state.copyWith(httpsUpgradeEnabled: enabled);
    await _saveBool(_kHttps, enabled);
  }

  Future<void> setBlockThirdPartyCookies(bool enabled) async {
    state = state.copyWith(blockThirdPartyCookies: enabled);
    await _saveBool(_kCookies, enabled);
  }

  Future<void> setAntiFingerprinting(bool enabled) async {
    state = state.copyWith(antiFingerprintingEnabled: enabled);
    await _saveBool(_kFingerprint, enabled);
  }

  /// Registra anuncios o rastreadores bloqueados en una pestaña y acumula el total.
  Future<void> recordBlocked(String tabId, {int count = 1}) async {
    if (count <= 0) return;
    final currentTabCount = state.blockedByTab[tabId] ?? 0;
    final nextTotal = state.totalBlocked + count;
    state = state.copyWith(
      totalBlocked: nextTotal,
      blockedByTab: {...state.blockedByTab, tabId: currentTabCount + count},
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTotalBlocked, nextTotal);
  }

  /// Reinicia el contador de la pestaña al cambiar de dominio principal.
  void resetTabCount(String tabId) {
    if (!state.blockedByTab.containsKey(tabId)) return;
    final updated = Map<String, int>.from(state.blockedByTab)..remove(tabId);
    state = state.copyWith(blockedByTab: updated);
  }

  /// Registra un dominio que no soporta HTTPS para evitar bucles de actualización.
  void markHttpFallbackHost(String rawHost) {
    final host = normalizeHost(rawHost);
    if (host.isEmpty || state.httpFallbackHosts.contains(host)) return;
    state = state.copyWith(
      httpFallbackHosts: {...state.httpFallbackHosts, host},
    );
  }

  /// Sincroniza en caliente `ContentBlocker`, cookies y script en una WebView viva.
  Future<void> syncController(InAppWebViewController? controller, String url) =>
      BrowserWebViewSettingsFactory.syncShieldOnController(
        controller,
        url: url,
        effectiveShield: state.isEffectiveForUrl(url),
        blockThirdPartyCookies: state.blockThirdPartyCookies,
        antiFingerprinting: state.antiFingerprintingEnabled,
        dataSaver: state.dataSaverEnabled,
        blockImages: state.blockImagesOnCellular,
      );
}

final browserPrivacyShieldProvider =
    StateNotifierProvider<
      BrowserPrivacyShieldNotifier,
      BrowserPrivacyShieldState
    >((ref) => BrowserPrivacyShieldNotifier());
