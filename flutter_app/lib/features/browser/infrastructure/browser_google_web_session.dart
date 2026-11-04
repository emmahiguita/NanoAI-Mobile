import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../account/data/google_account_repository.dart';
import '../../account/domain/google_account_profile.dart';
import 'browser_google_identity_probe.dart';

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

  /// Mantiene los servicios de Google dentro del WebView integrado para conservar sus cookies.
  static bool handles(Uri uri) => false;

  /// No desvía a pestañas externas; la sesión vive en el CookieManager del WebView.
  static Future<bool> open(Uri uri) async => false;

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
      final all = <String, String>{};
      for (final c in [...accountsCookies, ...googleCookies]) {
        final name = c.name.trim();
        final value = (c.value?.toString() ?? '').trim();
        if (name.isNotEmpty && value.isNotEmpty) {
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
    if (after?.uriValue != currentUrl?.uriValue) return null;
    return _detectProfile(observedIdentity: identity);
  }

  /// Restaura solo una sesión web actual con correo observado.
  static Future<GoogleAccountProfile?> detectAuthenticatedProfile({
    GoogleAccountRepository? repository,
  }) => _detectProfile(repository: repository);

  /// Las cookies sin identidad no vinculan una cuenta de Nano.
  static Future<GoogleAccountProfile?> _detectProfile({
    GoogleAccountRepository? repository,
    ProbedGoogleIdentity? observedIdentity,
  }) async {
    final cookieHeader = await _readGoogleAuthCookieHeader();
    if (cookieHeader.isEmpty) {
      _sessionStream.add(const GoogleAccountProfile.unconfigured());
      return null;
    }
    // El DOM puede contener el correo de un formulario o de otra cuenta.
    final verified = await BrowserGoogleIdentityProbe.fetchFromCookies(
      cookieHeader,
    );
    if (verified == null ||
        !verified.hasEmail ||
        await _readGoogleAuthCookieHeader() != cookieHeader) {
      _sessionStream.add(const GoogleAccountProfile.unconfigured());
      return null;
    }
    final identity =
        observedIdentity?.email.trim().toLowerCase() ==
            verified.email.trim().toLowerCase()
        ? observedIdentity!
        : verified;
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
