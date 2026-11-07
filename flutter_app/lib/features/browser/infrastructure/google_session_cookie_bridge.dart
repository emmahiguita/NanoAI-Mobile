import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../account/data/google_account_repository.dart';
import '../../account/domain/google_account_profile.dart';
import 'browser_google_web_session.dart';

/// Puente bidireccional entre la sesión de Google de Nano AI y el WebView integrado.
///
/// QUÉ HACE:
/// - Sincroniza cookies e identificadores de sesión hacia y desde el InAppWebView.
/// - Permite que Gemini Web, YouTube y Google Docs reconozcan la cuenta activa.
/// - Inyecta 'authuser' o 'login_hint' en URLs de Google para seleccionar la cuenta.
/// - Limpia las cookies al cerrar sesión de forma segura y consistente.
class GoogleSessionCookieBridge {
  static final List<String> googleDomains = [
    'https://accounts.google.com',
    'https://www.google.com',
    'https://gemini.google.com',
    'https://docs.google.com',
    'https://youtube.com',
  ];

  /// Sincroniza el perfil autenticado en Nano hacia el almacén de cookies del WebView.
  static Future<void> syncProfileToWebViewCookies(
    GoogleAccountProfile profile,
  ) async {
    if (!profile.isConnected || profile.email.trim().isEmpty) return;

    try {
      final manager = CookieManager.instance();
      final cleanEmail = profile.email.trim();

      for (final domain in googleDomains) {
        final uri = WebUri(domain);
        await manager.setCookie(
          url: uri,
          name: 'NANO_SESSION_USER',
          value: cleanEmail,
          domain: uri.host,
          isSecure: true,
          sameSite: HTTPCookieSameSitePolicy.LAX,
        );
      }
    } catch (_) {}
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

  /// Ajusta una URL del ecosistema Google para abrir directamente con la cuenta activa.
  static String prepareGoogleUrl(String url, {String? activeEmail}) {
    final cleanUrl = url.trim();
    if (activeEmail == null || activeEmail.trim().isEmpty) return cleanUrl;

    final uri = Uri.tryParse(cleanUrl);
    if (uri == null || !BrowserGoogleWebSession.isGoogleHost(uri.host)) {
      return cleanUrl;
    }

    final email = activeEmail.trim();
    final qp = Map<String, String>.from(uri.queryParameters);

    // Si ya tiene authuser o login_hint, preservarlo
    if (qp.containsKey('authuser') || qp.containsKey('login_hint')) {
      return cleanUrl;
    }

    // Google Docs, Sheets, Drive y Gemini aceptan authuser=<email>
    if (uri.host.contains('docs.google.com') ||
        uri.host.contains('drive.google.com') ||
        uri.host.contains('gemini.google.com')) {
      qp['authuser'] = email;
      return uri.replace(queryParameters: qp).toString();
    }

    // accounts.google.com acepta login_hint=<email>
    if (uri.host.contains('accounts.google.com')) {
      qp['login_hint'] = email;
      return uri.replace(queryParameters: qp).toString();
    }

    return cleanUrl;
  }

  /// Sincroniza desde las cookies del navegador hacia el repositorio de cuenta.
  static Future<GoogleAccountProfile?> syncWebViewCookiesToProfile({
    GoogleAccountRepository? repository,
  }) async {
    return BrowserGoogleWebSession.detectAuthenticatedProfile(
      repository: repository,
    );
  }
}
