/// Describe requisitos estables de compatibilidad para sitios concretos.
///
/// La decisión vive fuera de la UI para no repartir excepciones de dominio
/// entre menús, pestañas y callbacks del WebView.
class BrowserSiteProfile {
  const BrowserSiteProfile._();

  static const _mobileHostSuffixes = <String>{
    'tiktok.com',
    'tiktokv.com',
    'tiktokcdn.com',
    'tiktokcdn-us.com',
    'ttwstatic.com',
  };

  static bool _matchesHost(String host, String suffix) =>
      host == suffix || host.endsWith('.$suffix');

  static bool isTikTokWebUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final host = uri.host.toLowerCase();
    return _mobileHostSuffixes.any((suffix) => _matchesHost(host, suffix));
  }

  /// Verifica si la URL pertenece a YouTube o sus subdominios oficiales.
  static bool isYouTubeUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    final host = uri.host.toLowerCase();
    return host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtu.be';
  }

  /// TikTok y YouTube en móvil requieren identidad móvil táctil y viewport responsive;
  /// el modo escritorio respeta la preferencia explícita del usuario.
  static bool requiresMobileIdentity(
    String rawUrl, {
    bool userDesktopMode = false,
  }) => (isTikTokWebUrl(rawUrl) || isYouTubeUrl(rawUrl)) && !userDesktopMode;

  static bool usesAdaptiveDesktop({
    required String url,
    required bool userDesktopMode,
  }) => userDesktopMode && isTikTokWebUrl(url);

  /// TikTok y YouTube en modo móvil usan el ancho nativo del dispositivo; en modo
  /// escritorio habilitan `useWideViewPort` + `loadWithOverviewMode` para lienzo 1280px.
  static bool usesDeviceWidthLayout(
    String rawUrl, {
    bool userDesktopMode = false,
  }) =>
      (isTikTokWebUrl(rawUrl) || isYouTubeUrl(rawUrl)) &&
      !usesDesktop(url: rawUrl, userDesktopMode: userDesktopMode);

  /// WhatsApp Web solo entrega su aplicación completa con identidad desktop.
  static bool requiresDesktopIdentity(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    return uri?.scheme == 'https' &&
        uri?.host.toLowerCase() == 'web.whatsapp.com';
  }

  /// Respeta la preferencia del usuario y fuerza desktop solo donde es requisito.
  static bool usesDesktop({
    required String url,
    required bool userDesktopMode,
  }) => userDesktopMode || requiresDesktopIdentity(url);

  /// Alinea m.youtube.com <-> www.youtube.com al alternar versión de escritorio
  /// conservando el instante de reproducción (`t`) para no reiniciar la canción.
  static String? alignYouTubeHost(
    String rawUrl, {
    required bool desktop,
    int? resumeSeconds,
  }) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    final host = uri.host.toLowerCase();
    if (desktop && host == 'm.youtube.com') {
      final params = Map<String, String>.from(uri.queryParameters)
        ..['app'] = 'desktop'
        ..['persist_app'] = '1';
      if (resumeSeconds != null && resumeSeconds > 1 && uri.path == '/watch') {
        params['t'] = '${resumeSeconds}s';
      }
      return uri
          .replace(host: 'www.youtube.com', queryParameters: params)
          .toString();
    }
    if (!desktop && (host == 'www.youtube.com' || host == 'youtube.com')) {
      final params = Map<String, String>.from(uri.queryParameters)
        ..['app'] = 'm'
        ..['persist_app'] = '1';
      if (resumeSeconds != null && resumeSeconds > 1 && uri.path == '/watch') {
        params['t'] = '${resumeSeconds}s';
      }
      return uri
          .replace(host: 'm.youtube.com', queryParameters: params)
          .toString();
    }
    return null;
  }
}
