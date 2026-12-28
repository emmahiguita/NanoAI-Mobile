// QUÉ: Registro seguro de handlers de JavaScript para el WebView de Nano Browser.
// CÓMO: Valida el origen HTTPS de las solicitudes de guardado de credenciales,
//   sincroniza gestos de zoom y contabiliza bloqueos del escudo de privacidad.
// POR QUÉ: Aplica OWASP MASTG e impide inyección fraudulenta manteniendo archivos < 199 líneas.

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_music_discovery.dart';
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

  /// Recibe eventos en vivo (red, consola y selector DOM) desde [BrowserDevToolsJsProbe].
  static void attachDevToolsHandler({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
    required void Function(Map<dynamic, dynamic> event) onEvent,
  }) {
    ctrl.addJavaScriptHandler(
      handlerName: 'nanoDevToolsEvent',
      callback: (args) {
        if (!isAlive() || args.isEmpty || args.first is! Map) return null;
        onEvent(args.first as Map);
        return null;
      },
    );
  }

  static void attachHandlers({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
    required void Function(String domain, String username, String password)
    onPromptSaveCredential,
    void Function(int count)? onBlocked,
    void Function(Map<dynamic, dynamic> event)? onDevToolsEvent,
  }) {
    if (onBlocked != null) {
      attachShieldHandler(ctrl: ctrl, isAlive: isAlive, onBlocked: onBlocked);
    }
    if (onDevToolsEvent != null) {
      attachDevToolsHandler(
        ctrl: ctrl,
        isAlive: isAlive,
        onEvent: onDevToolsEvent,
      );
    }
    attachMusicDiscoveryHandler(ctrl: ctrl, isAlive: isAlive);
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

  /// Conecta el motor `BrowserMusicDiscovery` (28 géneros + anillo de gusto) con `musicaTE` en YouTube.
  static void attachMusicDiscoveryHandler({
    required InAppWebViewController ctrl,
    required bool Function() isAlive,
  }) {
    ctrl.addJavaScriptHandler(
      handlerName: 'nanoMusicDiscoveryQuery',
      callback: (args) async {
        if (!isAlive()) return null;
        final currentUrl = await ctrl.getUrl();
        if (!isAlive() || currentUrl == null) return null;
        final host = currentUrl.host.trim().toLowerCase();
        if (host != 'youtube.com' && !host.endsWith('.youtube.com')) return null;
        final payload = (args.isNotEmpty && args.first is Map)
            ? args.first as Map
            : const <dynamic, dynamic>{};
        final tokens = (payload['tokens'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];
        final authors = (payload['authors'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];
        final intentStr = payload['intent']?.toString();
        final isTropicalMode = intentStr == 'tropical';
        final forcedGenre = payload['genre']?.toString().trim();
        final pick = BrowserMusicDiscovery.nextPick(
          currentTitle: payload['title']?.toString(),
          currentArtist: payload['artist']?.toString(),
          preferBeats: (intentStr == 'beats' || isTropicalMode)
              ? true
              : (intentStr == 'songs' ? false : null),
          forceTropical: isTropicalMode,
          forcedTag: (forcedGenre != null && forcedGenre.isNotEmpty)
              ? forcedGenre
              : null,
          desktopMode: payload['desktop'] == true || host.startsWith('www.'),
          learnedTokens: tokens,
          learnedAuthors: authors,
          playedSec: (payload['playedSec'] as num?)?.toInt() ?? 0,
          durationSec: (payload['durationSec'] as num?)?.toInt() ?? 0,
        );
        return <String, String>{
          'query': pick.query,
          'label': pick.label,
          'tag': pick.tag,
          'url': pick.url,
        };
      },
    );
  }
}
