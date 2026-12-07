import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import 'browser_security_firewall.dart';

/// Abre páginas en el perfil web de Android, separado de las WebViews de Nano.
abstract final class BrowserSystemWebSession {
  static final youtubeHome = Uri.https('m.youtube.com', '/');
  static final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static final _videoTime = RegExp(r'^[0-9hms]+$');

  /// Acepta solo las direcciones HTTPS oficiales para el traspaso de YouTube.
  static bool isYouTube(Uri uri) =>
      uri.scheme == 'https' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      const {
        'youtube.com',
        'www.youtube.com',
        'm.youtube.com',
        'music.youtube.com',
        'youtu.be',
      }.contains(uri.host);

  /// Identifica el salto de YouTube a su aplicación nativa en iOS.
  static bool isYouTubeAppScheme(String scheme) =>
      scheme == 'youtube' || scheme == 'vnd.youtube';

  /// En modo móvil conserva m.youtube.com; solo alterna a escritorio si se solicita.
  static Uri? alternateYouTubeAddress(Uri? failed, {bool desktop = false}) {
    if (failed == null || !isYouTube(failed)) return null;
    final targetHost = desktop ? 'www.youtube.com' : 'm.youtube.com';
    if (failed.host == targetHost) return null;
    return failed.replace(host: targetHost);
  }

  /// Normaliza la dirección inicial de YouTube para asegurar diseño táctil responsive en móviles.
  static String initialYouTubeAddress(String address, {bool desktop = false}) {
    final uri = Uri.tryParse(address);
    if (uri == null || !isYouTube(uri)) return address;
    final targetHost = desktop ? 'www.youtube.com' : 'm.youtube.com';
    if (uri.host == targetHost) return address;
    return uri.replace(host: targetHost).toString();
  }

  /// Traduce un enlace de vídeo a HTTPS en la misma pestaña y evita volver a cargarlo.
  static Future<void> keepYouTubeInBrowser(
    InAppWebViewController controller,
    Uri deepLink, {
    required bool userGesture,
    required bool Function() isAlive,
  }) async {
    final page = (await controller.getUrl())?.uriValue;
    if (!isAlive() || (!userGesture && (page == null || !isYouTube(page)))) {
      return;
    }
    final id =
        deepLink.queryParameters['v'] ??
        [
          deepLink.host,
          ...deepLink.pathSegments,
        ].where(_videoId.hasMatch).firstOrNull;
    if (id == null || !_videoId.hasMatch(id)) return;
    final time = deepLink.queryParameters['t'];
    final sameVideo =
        page != null &&
        isYouTube(page) &&
        (page.queryParameters['v'] == id || page.pathSegments.lastOrNull == id);
    if (sameVideo) return;
    final target = Uri.https(youtubeHome.host, '/watch', {
      'v': id,
      if (time != null && _videoTime.hasMatch(time)) 't': time,
    });
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(target)));
  }

  /// Detecta el enlace de acceso de YouTube y su salto a Google.
  static bool isYouTubeSignIn(Uri uri, {Uri? source}) =>
      (isYouTube(uri) && _isSignInPath(uri)) ||
      (uri.host == 'accounts.google.com' &&
          isGoogleAccountService(uri) &&
          ((source != null && isYouTube(source)) ||
              uri.queryParameters['service'] == 'youtube'));

  /// Conserva la página o el video. Nunca reenvía una URL de autenticación.
  static Uri youtubePlaybackPage(Uri? source) =>
      source != null && isYouTube(source) && !_isSignInPath(source)
      ? source
      : youtubeHome;

  static bool _isSignInPath(Uri uri) =>
      uri.path == '/signin' || uri.path.startsWith('/signin/');

  static const _googleAccountServices = {
    'accounts.google.com',
    'myaccount.google.com',
    'mail.google.com',
    'gmail.com',
    'www.gmail.com',
    'drive.google.com',
    'docs.google.com',
    'calendar.google.com',
    'photos.google.com',
    'contacts.google.com',
    'keep.google.com',
    'meet.google.com',
    'gemini.google.com',
  };

  /// Selecciona servicios con cuenta sin desviar búsquedas web de Google.
  static bool isGoogleAccountService(Uri uri) =>
      uri.scheme == 'https' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      _googleAccountServices.contains(uri.host);

  /// Los flujos federados deben empezar en el sitio original dentro del mismo navegador.
  static bool isGoogleOAuth(Uri uri) =>
      isGoogleAccountService(uri) &&
      uri.host == 'accounts.google.com' &&
      (uri.path == '/o/oauth2' ||
          uri.path.startsWith('/o/oauth2/') ||
          uri.path.startsWith('/signin/oauth') ||
          uri.path.startsWith('/gsi/') ||
          uri.queryParameters.containsKey('client_id'));

  /// Valida el destino inicial y usa una Custom Tab normal con sus propias cookies.
  static bool canOpen(Uri uri) =>
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.userInfo.isEmpty &&
      BrowserSecurityFirewall.evaluateUri(uri).isAllowed;

  /// Si no hay Custom Tabs, usa el navegador predeterminado del teléfono.
  static Future<bool> open(Uri uri) async {
    if (!canOpen(uri)) return false;
    _AutoDisposeCustomTab? tab;
    try {
      if (await ChromeSafariBrowser.isAvailable()) {
        tab = _AutoDisposeCustomTab();
        await tab.open(
          url: WebUri(uri.toString()),
          settings: ChromeSafariBrowserSettings(showTitle: true),
        );
        return true;
      }
    } catch (_) {
      tab?.dispose();
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

/// Libera automáticamente el MethodChannel de [ChromeSafariBrowser] al cerrarse la pestaña.
class _AutoDisposeCustomTab extends ChromeSafariBrowser {
  @override
  void onClosed() {
    dispose();
  }
}
