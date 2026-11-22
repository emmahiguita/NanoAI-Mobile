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

  /// TikTok y YouTube móvil usan el ancho del dispositivo para un diseño táctil fluido.
  static bool usesDeviceWidthLayout(String rawUrl) =>
      isTikTokWebUrl(rawUrl) || isYouTubeUrl(rawUrl);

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
  /// para evitar el estado híbrido MWEB + UA Windows que rompe la reproducción.
  static String? alignYouTubeHost(String rawUrl, {required bool desktop}) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    final host = uri.host.toLowerCase();
    if (desktop && host == 'm.youtube.com') {
      final params = Map<String, String>.from(uri.queryParameters)
        ..remove('app')
        ..['app'] = 'desktop';
      return uri
          .replace(host: 'www.youtube.com', queryParameters: params)
          .toString();
    }
    if (!desktop && (host == 'www.youtube.com' || host == 'youtube.com')) {
      final params = Map<String, String>.from(uri.queryParameters)
        ..remove('app');
      return uri
          .replace(
            host: 'm.youtube.com',
            queryParameters: params.isEmpty ? null : params,
          )
          .toString();
    }
    return null;
  }
}
