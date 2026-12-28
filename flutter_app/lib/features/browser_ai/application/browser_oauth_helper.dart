// browser_oauth_helper.dart — Manejador de autenticación OAuth externa segura.
// QUÉ HACE: Abre flujos de inicio de sesión (Google, Apple, GitHub) en el navegador del sistema.
// CÓMO FUNCIONA: Emplea url_launcher con LaunchMode.externalApplication para evitar el bloqueo 403 de Google WebView.
// POR QUÉ: Google bloquea OAuth en WebViews embebidos; Nano nunca solicita ni almacena credenciales del usuario.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class BrowserOAuthHelper {
  const BrowserOAuthHelper();

  /// User-Agent moderno de Chrome Mobile para evitar que Google detecte el WebView embebido (; wv).
  static const String safeMobileChromeUserAgent =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36';

  /// User-Agent moderno de Safari en iPhone para evitar bloqueos de WebView embebido en iOS.
  static const String safeMobileIosUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

  /// Retorna el User-Agent móvil acorde a la plataforma activa.
  static String get safeMobileUserAgent =>
      !kIsWeb && Platform.isIOS ? safeMobileIosUserAgent : safeMobileChromeUserAgent;

  static bool _matchesHost(String host, String domain) =>
      host == domain || host.endsWith('.$domain');

  /// Determina si una URL corresponde a un proveedor de autenticación federada (OAuth).
  static bool isOAuthUrl(Uri url) {
    final host = url.host.toLowerCase();
    return _matchesHost(host, 'accounts.google.com') ||
        _matchesHost(host, 'appleid.apple.com') ||
        _matchesHost(host, 'facebook.com') ||
        _matchesHost(host, 'fb.com') ||
        (_matchesHost(host, 'github.com') && url.path.startsWith('/login/oauth')) ||
        _matchesHost(host, 'login.microsoftonline.com');
  }

  /// Abre la URL en el navegador externo del sistema (Chrome, Firefox, etc.) de manera 100% segura.
  static Future<bool> openInSystemBrowser(Uri url) async {
    try {
      if (await canLaunchUrl(url)) {
        return await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint('[BrowserOAuthHelper] Error abriendo navegador del sistema: $e');
    }
    return false;
  }
}
