import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'browser_adblock_catalog.dart';
import 'browser_adblock_network_interceptor.dart';
import 'browser_adblock_scripts.dart';
import 'browser_webkit_filter_rules.dart';

/// Motor de reglas de privacidad, bloqueo de anuncios/rastreadores y protección
/// anti-fingerprinting para Nano Browser (inspirado en Brave Shields / EasyList).
///
/// - QUÉ HACE: Compila reglas nativas `ContentBlocker` ejecutadas en el hilo de
///   fondo del WebView, filtra dominios de rastreo/publicidad, limpia parámetros
///   de seguimiento (`utm_*`, `fbclid`, `gclid`) e inyecta defensas cosméticas.
/// - CÓMO SE CONECTA: Consumido por `BrowserWebViewSettingsFactory`,
///   `BrowserWebViewNavigationGuard` y `BrowserWebViewSurface`.
/// - POR QUÉ: Bloquea anuncios y telemetría directamente en el motor nativo sin
///   saturar el MethodChannel de Flutter por cada sub-recurso.
abstract final class BrowserPrivacyShieldRules {
  static const String shieldScriptGroup = 'nano_privacy_shield';
  static const String youtubeSkipperScriptGroup = 'nano_yt_ad_skipper';

  /// Nombre de grupo del interceptor de red de anuncios (inyectado antes del skipper).
  static const String networkInterceptorScriptGroup = 'nano_ad_net_interceptor';

  /// Script que intercepta fetch/XHR para bloquear manifests de anuncios antes de cargar.
  static String get networkInterceptorScript =>
      BrowserAdblockNetworkInterceptor.script;

  /// Dominios principales de redes publicitarias y rastreadores (EasyList / EasyPrivacy).
  static Set<String> get blockedDomains => BrowserAdblockCatalog.blockedDomains;

  /// Parámetros de seguimiento en URL que se eliminan para proteger la privacidad.
  static Set<String> get trackingQueryParams =>
      BrowserAdblockCatalog.trackingQueryParams;

  /// Selectores CSS cosméticos seguros para ocultar contenedores de banners residuales.
  static String get cosmeticSelectors =>
      BrowserAdblockCatalog.cosmeticSelectors;

  /// Determina si un host coincide con un dominio bloqueado o subdominio suyo
  /// caminando sus etiquetas por puntos en O(etiquetas) sin crear cadenas.
  static bool isBlockedHost(String rawHost) {
    final host = rawHost.trim().toLowerCase();
    if (host.isEmpty) return false;
    if (blockedDomains.contains(host)) return true;
    var dot = host.indexOf('.');
    while (dot != -1 && dot + 1 < host.length) {
      if (blockedDomains.contains(host.substring(dot + 1))) return true;
      dot = host.indexOf('.', dot + 1);
    }
    return false;
  }

  /// Verifica si el host de la página actual está en la lista de excepciones del usuario.
  static bool isSiteAllowlisted(
    String? pageHost,
    Set<String> allowlistedHosts,
  ) {
    if (pageHost == null || pageHost.isEmpty || allowlistedHosts.isEmpty) {
      return false;
    }
    final clean = pageHost.trim().toLowerCase().replaceFirst(
      RegExp(r'^www\.'),
      '',
    );
    return allowlistedHosts.contains(clean);
  }

  /// Evalúa si una URL debe bloquearse considerando el origen de la página y las excepciones.
  static bool shouldBlockUrl(
    Uri uri, {
    String? pageHost,
    Set<String> allowlistedHosts = const {},
  }) {
    if (isSiteAllowlisted(pageHost, allowlistedHosts)) return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    if (isBlockedHost(host)) return true;
    return BrowserAdblockCatalog.adPathRegex.hasMatch(uri.path);
  }

  /// Retira rastreo sin recodificar parámetros de reproducción, firmas o fragmentos.
  static Uri stripTrackingParameters(Uri uri) {
    if (!uri.hasQuery) return uri;
    final parameters = uri.query.split('&');
    final kept = parameters
        .where((part) => !_isTrackingParameter(part))
        .toList();
    if (kept.length == parameters.length) return uri;
    if (kept.isNotEmpty) return uri.replace(query: kept.join('&'));
    final original = uri.toString();
    final fragment = uri.hasFragment ? '#${uri.fragment}' : '';
    return Uri.parse(
      '${original.substring(0, original.indexOf('?'))}$fragment',
    );
  }

  /// Decodifica únicamente el nombre y conserva campos con codificación desconocida.
  static bool _isTrackingParameter(String parameter) {
    final separator = parameter.indexOf('=');
    final rawName = separator < 0 ? parameter : parameter.substring(0, separator);
    final rawVal = separator < 0 ? '' : parameter.substring(separator + 1);
    try {
      final name = Uri.decodeQueryComponent(rawName).toLowerCase();
      if (trackingQueryParams.contains(name) || name.startsWith('utm_')) return true;
      return name == 'feature' && Uri.decodeQueryComponent(rawVal).toLowerCase() == 'shared';
    } on FormatException {
      return false;
    } on ArgumentError {
      return false;
    }
  }

  /// Indica si la plataforma soporta `ContentBlocker` nativos de WebView sin excepción.
  /// En Windows/Linux `ContentBlockerActionType.BLOCK` devuelve `null` y falla en runtime.
  static bool get supportsNativeContentBlockers =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Construye la lista nativa de `ContentBlocker` para `InAppWebViewSettings`.
  static final List<ContentBlocker> _fallbackBlockers =
      supportsNativeContentBlockers
          ? _buildBlockers()
          : const <ContentBlocker>[];

  /// WebKit recibe la traducción Brave completa, con sus excepciones ordenadas.
  static List<ContentBlocker> get nativeContentBlockers =>
      !supportsNativeContentBlockers
          ? const <ContentBlocker>[]
          : (BrowserWebkitFilterRules.current.isEmpty
                ? _fallbackBlockers
                : BrowserWebkitFilterRules.current);

  /// Arma la lista de reglas de bloqueo (rutas de anuncios de YouTube + dominios).
  /// En Android el plugin evalúa cada regla con `Matcher.matches()` en
  /// `shouldInterceptRequest`: la regex debe cubrir la URL COMPLETA, por eso cada
  /// patrón de ruta va envuelto en `.*…`. No se incluye una regla cosmética `.*`:
  /// el plugin ejecutaba `evaluateJavascript` con `innerHTML` por cada subrecurso
  /// (bloqueado por Trusted Types en YouTube). La cosmética vive en el shield script.
  static List<ContentBlocker> _buildBlockers() {
    const ytAdUrlPatterns = [
      r'youtube\.com/api/stats/ads',
      r'youtube\.com/youtubei/v1/player/ad_break',
      r'youtube\.com/_get_ads',
      r'youtube\.com/pagead/',
      r'youtube\.com/ptracking',
      r'youtube\.com/get_midroll_info',
      r'youtube\.com/ytcs/adinteraction',
      r'youtube\.com/api/stats/delayplay.*ad',
      r'googleads\.g\.doubleclick\.net/pagead/interaction',
      r'googlesyndication\.com/pagead/js',
    ];
    final blockers = <ContentBlocker>[
      for (final pattern in ytAdUrlPatterns)
        ContentBlocker(
          trigger: ContentBlockerTrigger(urlFilter: '.*$pattern.*'),
          action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
        ),
      // Bloqueo por dominio de redes publicitarias.
      // Omite `doubleclick.net` raíz para que `static.doubleclick.net/instream/ad_status.js`
      // llegue a `BrowserResourceReplacements` y reciba el stub 200 OK `google_ad_status=1`.
      for (final domain in blockedDomains)
        if (domain != 'doubleclick.net')
          ContentBlocker(
            trigger: ContentBlockerTrigger(
              urlFilter: 'https?://([a-z0-9-]+\\.)*${RegExp.escape(domain)}/.*',
            ),
            action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
          ),
    ];
    return List<ContentBlocker>.unmodifiable(blockers);
  }

  /// Construye el script para bloquear telemetría y proteger contra huella digital.
  static String buildShieldScript({
    required bool antiFingerprinting,
    bool dataSaver = false,
  }) => BrowserAdblockScripts.buildShieldScript(
    antiFingerprinting: antiFingerprinting,
    dataSaver: dataSaver,
  );

  /// Construye el script auto-skipper para anuncios de YouTube con ahorro de datos en música.
  static String buildYouTubeAdSkipperScript({
    bool dataSaver = false,
    bool rewritePlayerData = true,
  }) => BrowserAdblockScripts.buildYouTubeAdSkipperScript(
    dataSaver: dataSaver,
    rewritePlayerData: rewritePlayerData,
  );
}
