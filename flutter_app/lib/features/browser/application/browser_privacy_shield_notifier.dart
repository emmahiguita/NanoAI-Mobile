import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/browser_privacy_shield_state.dart';
import '../infrastructure/browser_webview_settings_factory.dart';
import 'browser_network_policy_guard.dart';
import 'browser_thermal_guard.dart';

export '../domain/browser_privacy_shield_state.dart';

part 'browser_privacy_shield_storage.part.dart';
part 'browser_privacy_shield_settings.part.dart';

/// Controlador de estado y persistencia del Escudo de Privacidad y Ahorro Real de Datos.
class BrowserPrivacyShieldNotifier
    extends StateNotifier<BrowserPrivacyShieldState> with _ShieldControllerSettings {
  late final Future<SharedPreferences> _preferences;
  late final Future<void> _loaded;
  Future<void> _counterWrite = Future<void>.value();
  Timer? _counterTimer;
  int _initialBlockedTotal = 0;
  int _blockedSinceStart = 0;
  final _pendingByTab = <String, int>{};
  int _pendingDataSaved = 0;
  Timer? _publishTimer;

  BrowserPrivacyShieldNotifier() : super(const BrowserPrivacyShieldState()) {
    _preferences = SharedPreferences.getInstance();
    _loaded = _load();
  }

  /// Permite construir el primer documento con las preferencias ya restauradas.
  Future<void> get ready => _loaded;

  Future<void> _load() async {
    final prefs = await _preferences;
    if (!mounted) return;
    final res = _ShieldPrefsStorage.restore(prefs, state, _blockedSinceStart);
    _initialBlockedTotal = res.initialBlocked;
    state = res.restored;
  }

  static String normalizeHost(String rawHost) =>
      rawHost.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');

  Future<void> _updateFlag(String key, bool val, BrowserPrivacyShieldState next) async {
    state = next;
    await (await _preferences).setBool(key, val);
  }

  /// Activa o desactiva el Escudo de Privacidad global y persiste la preferencia.
  Future<void> setShieldEnabled(bool enabled) =>
      _updateFlag(_ShieldPrefsStorage.shield, enabled, state.copyWith(shieldEnabled: enabled));

  /// Cambia entre Estándar, Estricto y Compatibilidad ajustando políticas coherentes.
  Future<void> setShieldLevel(BrowserShieldLevel level) async {
    final strict = level == BrowserShieldLevel.strict;
    final blockCookies = strict ? true : state.blockThirdPartyCookies;
    final antiFp = strict ? true : state.antiFingerprintingEnabled;
    state = state.copyWith(
      shieldLevel: level,
      blockThirdPartyCookies: blockCookies,
      antiFingerprintingEnabled: antiFp,
    );
    await _ShieldPrefsStorage.writeLevelPolicy(_preferences, level, blockCookies, antiFp);
  }

  /// Activa o desactiva la excepción de cookies de terceros para un sitio en Compatibilidad.
  Future<bool> toggleSiteCookieException(String rawHost) async {
    final host = normalizeHost(rawHost);
    if (host.isEmpty) return false;
    final updated = Set<String>.from(state.cookieExceptionHosts);
    final added = updated.contains(host) ? !updated.remove(host) : updated.add(host);
    state = state.copyWith(cookieExceptionHosts: updated);
    await (await _preferences)
        .setStringList(_ShieldPrefsStorage.cookieExceptions, updated.toList());
    return added;
  }

  Future<void> setBlockCookieBanners(bool v) =>
      _updateFlag(_ShieldPrefsStorage.cookieBanners, v, state.copyWith(blockCookieBanners: v));

  Future<void> setDataSaverEnabled(bool v) =>
      _updateFlag(_ShieldPrefsStorage.dataSaver, v, state.copyWith(dataSaverEnabled: v));

  /// Activa o desactiva el modo música solo audio sin descarga de vídeo en red.
  Future<void> setAudioOnlyMusicEnabled(bool v) =>
      _updateFlag(_ShieldPrefsStorage.audioOnlyMusic, v, state.copyWith(audioOnlyMusicEnabled: v));

  Future<void> setBlockImagesOnCellular(bool v) =>
      _updateFlag(_ShieldPrefsStorage.blockImages, v, state.copyWith(blockImagesOnCellular: v));

  /// Alterna la excepción del escudo por dominio y persiste la allowlist.
  /// Devuelve `true` si el escudo quedó activo para [rawHost] (removido de allowlist).
  Future<bool> toggleSiteShield(String rawHost) async {
    final host = normalizeHost(rawHost);
    if (host.isEmpty) return state.shieldEnabled;
    final updated = Set<String>.from(state.allowlistedHosts);
    final shieldActiveForSite = updated.remove(host);
    if (!shieldActiveForSite) updated.add(host);
    state = state.copyWith(allowlistedHosts: updated);
    await (await _preferences)
        .setStringList(_ShieldPrefsStorage.allowlist, updated.toList());
    return shieldActiveForSite;
  }

  Future<void> setHttpsUpgrade(bool v) => _updateFlag(_ShieldPrefsStorage.https, v, state.copyWith(httpsUpgradeEnabled: v));
  Future<void> setBlockThirdPartyCookies(bool v) => _updateFlag(_ShieldPrefsStorage.cookies, v, state.copyWith(blockThirdPartyCookies: v));
  Future<void> setAntiFingerprinting(bool v) => _updateFlag(_ShieldPrefsStorage.fingerprint, v, state.copyWith(antiFingerprintingEnabled: v));
  void recordBlocked(String tabId, {int count = 1}) => _bumpBlocked(tabId, requests: count);
  /// Cuenta solicitudes interceptadas antes de salir a la red.
  void recordDataSaved(String tabId) => _bumpBlocked(tabId, requests: 1, fromDataSaver: true);

  void _bumpBlocked(
    String tabId, {
    required int requests,
    bool fromDataSaver = false,
  }) {
    if (requests <= 0 || !mounted) return;
    _blockedSinceStart += requests;
    if (fromDataSaver) _pendingDataSaved += requests;
    _pendingByTab.update(tabId, (previous) => previous + requests,
        ifAbsent: () => requests);
    _publishTimer ??= Timer(const Duration(milliseconds: 250), _publishCounters);
    _counterTimer ??= Timer(const Duration(seconds: 1), _queueCounterWrite);
  }

  /// Agrupa ráfagas de red para evitar copias y reconstrucciones por cada recurso.
  void _publishCounters() {
    _publishTimer = null;
    if (!mounted) return;
    final counts = Map<String, int>.from(state.blockedByTab);
    for (final entry in _pendingByTab.entries) {
      counts.update(entry.key, (previous) => previous + entry.value,
          ifAbsent: () => entry.value);
    }
    final next = state.copyWith(
      totalBlocked: _initialBlockedTotal + _blockedSinceStart,
      dataSaverBlockedCount: state.dataSaverBlockedCount + _pendingDataSaved,
      blockedByTab: counts,
    );
    _pendingByTab.clear();
    _pendingDataSaved = 0;
    state = next;
  }

  void _queueCounterWrite() {
    _counterTimer?.cancel();
    _counterTimer = null;
    _counterWrite = _counterWrite.then((_) async {
      try {
        await _ShieldPrefsStorage.writeTotalBlocked(
          _loaded,
          _preferences,
          () => _initialBlockedTotal + _blockedSinceStart,
        );
      } catch (error) {
        debugPrint('Nano Browser: error al guardar el contador ($error).');
      }
    });
  }

  @override
  void dispose() {
    _publishTimer?.cancel();
    if (_counterTimer != null) _queueCounterWrite();
    super.dispose();
  }

  /// Descarta los contadores visibles y pendientes al navegar o cerrar la pestaña.
  void resetTabCount(String tabId) {
    _pendingByTab.remove(tabId);
    if (!state.blockedByTab.containsKey(tabId)) return;
    final updated = Map<String, int>.from(state.blockedByTab)..remove(tabId);
    state = state.copyWith(blockedByTab: updated);
  }

  void markHttpFallbackHost(String rawHost) {
    final host = normalizeHost(rawHost);
    if (host.isEmpty || state.httpFallbackHosts.contains(host)) return;
    state = state.copyWith(httpFallbackHosts: {...state.httpFallbackHosts, host});
  }


}

final browserPrivacyShieldReadyProvider = FutureProvider<void>(
  (ref) => ref.read(browserPrivacyShieldProvider.notifier).ready,
);

final browserPrivacyShieldProvider = StateNotifierProvider<
    BrowserPrivacyShieldNotifier, BrowserPrivacyShieldState>(
  (ref) => BrowserPrivacyShieldNotifier(),
);
