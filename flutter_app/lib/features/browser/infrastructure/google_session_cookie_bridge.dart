import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Administra la limpieza de cookies en los hosts usados por la sesión web de Google.
class GoogleSessionCookieBridge {
  static const legacyIdentityCookie = 'NANO_SESSION_USER';
  static final List<String> googleDomains = [
    'https://accounts.google.com',
    'https://www.google.com',
    'https://gemini.google.com',
    'https://docs.google.com',
    'https://youtube.com',
  ];

  static Future<void>? _legacyCleanup;

  /// Comparte la limpieza del identificador de versiones previas entre pestañas.
  static Future<void> removeLegacyIdentityCookie() =>
      _legacyCleanup ??= _removeLegacyIdentityCookie();

  /// Usa el dominio de creación para retirar solo la cookie de Nano.
  static Future<void> _removeLegacyIdentityCookie() async {
    var removed = true;
    for (final domain in googleDomains) {
      final uri = WebUri(domain);
      try {
        final manager = CookieManager.instance();
        final cookie = await manager.getCookie(
          url: uri,
          name: legacyIdentityCookie,
        );
        if (cookie == null) continue;
        final deleted = await manager.deleteCookie(
          url: uri,
          name: legacyIdentityCookie,
          domain: cookie.domain ?? uri.host,
          path: cookie.path ?? '/',
        );
        removed = removed && deleted;
      } catch (_) {
        removed = false;
      }
    }
    if (!removed) _legacyCleanup = null;
  }

  /// Limpia las cookies de sesión de Google del WebView al cerrar sesión en Nano.
  static Future<void> clearGoogleCookies() async {
    try {
      final manager = CookieManager.instance();
      for (final domain in googleDomains) {
        final uri = WebUri(domain);
        final cookies = await manager.getCookies(url: uri);
        for (final cookie in cookies) {
          await manager.deleteCookie(
            url: uri,
            name: cookie.name,
            domain: cookie.domain,
            path: cookie.path ?? '/',
          );
        }
      }
    } catch (_) {}
  }

  /// Prepara URLs de Google y YouTube con la cuenta activa ('authuser' / 'login_hint').
  static String prepareGoogleUrl(String url, {String? activeEmail}) {
    final cleanUrl = url.trim();
    if (activeEmail == null || activeEmail.trim().isEmpty) return cleanUrl;

    final uri = Uri.tryParse(cleanUrl);
    if (uri == null) return cleanUrl;
    final host = uri.host.toLowerCase();
    final isGoogle = host == 'google.com' ||
        host.endsWith('.google.com') ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com');
    if (!isGoogle) return cleanUrl;

    final email = activeEmail.trim();
    final qp = Map<String, String>.from(uri.queryParameters);
    if (qp.containsKey('authuser') || qp.containsKey('login_hint')) {
      return cleanUrl;
    }

    if (host.contains('docs.google.com') ||
        host.contains('drive.google.com') ||
        host.contains('gemini.google.com') ||
        host.contains('mail.google.com') ||
        host.contains('sheets.google.com')) {
      qp['authuser'] = email;
      return uri.replace(queryParameters: qp).toString();
    }

    if (host.contains('accounts.google.com')) {
      qp['login_hint'] = email;
      return uri.replace(queryParameters: qp).toString();
    }

    return cleanUrl;
  }
}
