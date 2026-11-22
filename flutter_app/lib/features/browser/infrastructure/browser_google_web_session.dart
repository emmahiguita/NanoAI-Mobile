import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../account/data/google_account_repository.dart';
import '../../account/domain/google_account_profile.dart';
import 'browser_google_identity_probe.dart';
import 'google_session_cookie_bridge.dart';

/// Detecta, persiste y sincroniza la sesión web de Google del navegador integrado.
///
/// Cuando el usuario inicia sesión una vez con Google en el navegador (o popup OAuth),
/// este servicio detecta las cookies autenticadas de Google, extrae la identidad real
/// y sincroniza la sesión con Nano AI para no volver a solicitar acceso.
class BrowserGoogleWebSession {
  static const Set<String> _authCookieNames = {
    'SID',
    'HSID',
    'SSID',
    '__Secure-1PSID',
    '__Secure-3PSID',
    'LSID',
    'SAPISID',
  };

  static final StreamController<GoogleAccountProfile> _sessionStream =
      StreamController<GoogleAccountProfile>.broadcast();

  /// Flujo reactivo emitido cada vez que el navegador detecta o actualiza una sesión de Google.
  static Stream<GoogleAccountProfile> get sessionChanges =>
      _sessionStream.stream;

  /// Indica si el host pertenece al ecosistema autenticado de Google.
  static bool isGoogleHost(String host) {
    final h = host.trim().toLowerCase();
    return h == 'google.com' ||
        h.endsWith('.google.com') ||
        h == 'youtube.com' ||
        h.endsWith('.youtube.com');
  }

  /// Verifica si el CookieManager del navegador posee cookies activas de sesión de Google.
  static Future<String> _readGoogleAuthCookieHeader() async {
    try {
      final manager = CookieManager.instance();
      final accountsCookies = await manager.getCookies(
        url: WebUri('https://accounts.google.com'),
      );
      final googleCookies = await manager.getCookies(
        url: WebUri('https://www.google.com'),
      );
      final myAccountCookies = await manager.getCookies(
        url: WebUri('https://myaccount.google.com'),
      );
      final youtubeCookies = await manager.getCookies(
        url: WebUri('https://www.youtube.com'),
      );
      final all = <String, String>{};
      for (final c in [
        ...accountsCookies,
        ...googleCookies,
        ...myAccountCookies,
        ...youtubeCookies,
      ]) {
        final name = c.name.trim();
        final value = (c.value?.toString() ?? '').trim();
        if (name.isNotEmpty &&
            name != GoogleSessionCookieBridge.legacyIdentityCookie &&
            value.isNotEmpty) {
          all[name] = value;
        }
      }
      final hasAuth = all.keys.any(_authCookieNames.contains);
      if (!hasAuth) return '';
      return all.entries.map((e) => '${e.key}=${e.value}').join('; ');
    } catch (_) {
      return '';
    }
  }

  /// Comprueba si hay una sesión autenticada de Google activa en el navegador.
  static Future<bool> hasActiveGoogleCookies() async {
    final header = await _readGoogleAuthCookieHeader();
    return header.isNotEmpty;
  }

  /// Sincroniza la identidad de Google al terminar de cargar una página o popup del navegador.
  static Future<GoogleAccountProfile?> syncFromController(
    InAppWebViewController controller, {
    WebUri? url,
  }) async {
    final currentUrl = url ?? await controller.getUrl();
    final host = currentUrl?.uriValue.host ?? '';
    if (!isGoogleHost(host)) return null;
    final identity = await BrowserGoogleIdentityProbe.extractFromDom(
      controller,
    );
    final after = await controller.getUrl();
    final samePage = after?.uriValue == currentUrl?.uriValue;
    if (!samePage && !isGoogleHost(after?.uriValue.host ?? '')) return null;
    return _detectProfile(observedIdentity: samePage ? identity : null);
  }

  /// Restaura solo una sesión web actual con correo observado.
  static Future<GoogleAccountProfile?> detectAuthenticatedProfile({
    GoogleAccountRepository? repository,
  }) => _detectProfile(repository: repository);

  /// Vincula una cuenta de Nano a partir de una identidad web verificada.
  static Future<GoogleAccountProfile?> _detectProfile({
    GoogleAccountRepository? repository,
    ProbedGoogleIdentity? observedIdentity,
  }) async {
    await GoogleSessionCookieBridge.removeLegacyIdentityCookie();
    final cookieHeader = await _readGoogleAuthCookieHeader();
    final verified = cookieHeader.isNotEmpty
        ? await BrowserGoogleIdentityProbe.fetchFromCookies(cookieHeader)
        : null;
    final ProbedGoogleIdentity? identity;
    if (verified != null && verified.hasEmail) {
      identity = (observedIdentity != null && observedIdentity.hasEmail)
          ? observedIdentity
          : verified;
    } else if (observedIdentity != null && observedIdentity.hasEmail) {
      identity = observedIdentity;
    } else {
      if (cookieHeader.isEmpty) {
        _sessionStream.add(const GoogleAccountProfile.unconfigured());
      }
      return null;
    }
    final repo = repository ?? GoogleAccountRepository();
    final saved = await repo.loadProfile();
    final email = identity.email.trim();
    final sameAccount = saved.email.trim().toLowerCase() == email.toLowerCase();
    final displayName = identity.displayName.trim().isNotEmpty
        ? identity.displayName.trim()
        : email.split('@').first;
    final avatarUrl =
        identity.avatarUrl ?? (sameAccount ? saved.avatarUrl : null);
    final profile = GoogleAccountProfile(
      email: email,
      displayName: displayName,
      avatarUrl: avatarUrl,
      isConnected: true,
      identityVerified: true,
      isInternetReachable: true,
      lastSynced: DateTime.now(),
      browserAgentEnabled: true,
      googleSearchEnabled: true,
      cloudSyncEnabled: sameAccount && saved.cloudSyncEnabled,
      syncStatus: 'Sesión activa detectada en el navegador',
    );
    await repo.saveAuthenticatedProfile(profile);
    _sessionStream.add(profile);
    return profile;
  }
}
