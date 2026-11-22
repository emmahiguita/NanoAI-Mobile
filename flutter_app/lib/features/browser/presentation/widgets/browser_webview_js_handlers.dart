// QUÉ: Registro seguro de handlers de JavaScript para el WebView de Nano Browser.
// CÓMO: Valida el origen HTTPS de las solicitudes de guardado de credenciales,
//   sincroniza gestos de zoom y contabiliza bloqueos del escudo de privacidad.
// POR QUÉ: Aplica OWASP MASTG e impide inyección fraudulenta manteniendo archivos < 199 líneas.

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/browser_zoom_range.dart';

class BrowserWebViewJsHandlers {
  /// Registra el receptor de telemetría local del escudo antirrastreo por pestaña.
  static void attachShieldHandler({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
    required void Function(int count) onBlocked,
  }) {
    ctrl.addJavaScriptHandler(
      handlerName: 'nanoShieldBlocked',
      callback: (args) {
        if (!isAlive()) return null;
        final raw = args.isNotEmpty ? args.first : 1;
        if (raw is! num || !raw.isFinite || raw <= 0) return null;
        final count = raw.toInt().clamp(1, 50);
        onBlocked(count);
        return null;
      },
    );
  }

  /// Acepta solo una escala numérica del documento que sigue abierto.
  static void attachPinchZoomHandler({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
    required void Function(double) onZoom,
  }) {
    var latestGesture = 0;
    ctrl.addJavaScriptHandler(
      handlerName: 'nanoPinchZoomEnded',
      callback: (args) async {
        if (!isAlive() || args.length != 2) return null;
        final address = args[0];
        final scale = args[1];
        if (address is! String || scale is! num || !scale.isFinite) return null;
        final url = Uri.tryParse(address);
        if (url == null) return null;
        final gesture = ++latestGesture;
        try {
          final current = await ctrl.getUrl();
          if (isAlive() &&
              gesture == latestGesture &&
              current?.uriValue == url) {
            onZoom(BrowserZoomRange.normalize(scale.toDouble()));
          }
        } on PlatformException {
          // Un controlador cerrado no puede actualizar otra pestaña.
        }
        return null;
      },
    );
  }

  static bool isExcludedCredentialHost(String host) {
    final h = host.trim().toLowerCase();
    if (h.isEmpty) return true;
    if (h == 'web.whatsapp.com' ||
        h == 'whatsapp.com' ||
        h.endsWith('.whatsapp.com')) {
      return true;
    }
    return BrowserNavigationPolicy.isOAuthProviderHost(h);
  }

  static void attachHandlers({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
    required void Function(String domain, String username, String password)
    onPromptSaveCredential,
    void Function(int count)? onBlocked,
  }) {
    if (onBlocked != null) {
      attachShieldHandler(ctrl: ctrl, isAlive: isAlive, onBlocked: onBlocked);
    }
    ctrl.addJavaScriptHandler(
      handlerName: 'nanoSaveCredential',
      callback: (args) async {
        if (!isAlive() || args.length < 3) return null;
        final password = args[2]?.toString() ?? '';
        if (password.isEmpty) return null;
        final currentUrl = await ctrl.getUrl();
        if (!isAlive() || currentUrl == null) return null;
        final scheme = currentUrl.scheme.toLowerCase();
        final actualHost = currentUrl.host.trim().toLowerCase();
        final claimedHost = (args[0]?.toString() ?? '').trim().toLowerCase();
        if (scheme != 'https' || isExcludedCredentialHost(actualHost)) {
          return null;
        }
        if (claimedHost.isNotEmpty && claimedHost != actualHost) return null;
        onPromptSaveCredential(actualHost, args[1]?.toString() ?? '', password);
        return null;
      },
    );
  }
}
