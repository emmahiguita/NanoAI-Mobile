import '../domain/browser_privacy_shield_rules.dart';
import '../domain/browser_privacy_shield_state.dart';
import 'browser_https_first_guard.dart';
import 'browser_security_firewall.dart';

/// Prepara navegaciones GET antes de que una pestaña entregue la URL a WebView.
///
/// QUÉ HACE:
/// - Limpia parámetros conocidos de rastreo (`utm_*`, `fbclid`, `gclid`).
/// - Actualiza síncronamente a HTTPS solo dominios ya confirmados en `HttpsCapabilityCache`;
///   los dominios HTTP desconocidos pasan por sondeo TLS real + intersticial en el guard.
abstract final class BrowserNavigationPrivacy {
  static const _sensitiveParameters = {
    'access_token',
    'auth_token',
    'code',
    'googleaccessid',
    'oauth_token',
    'policy',
    'sig',
    'signature',
    'state',
    'token',
  };

  /// Conserva direcciones que la aplicación todavía no puede interpretar.
  static String prepareAddress(String address, BrowserPrivacyShieldState state) {
    final uri = Uri.tryParse(address);
    if (uri == null) return address;
    final target = prepare(uri, state);
    return target == uri ? address : target.toString();
  }

  /// Elimina identificadores conocidos y aplica upgrade síncrono si el host ya consta en caché TLS.
  /// Los enlaces firmados y los flujos de autenticación conservan su URL.
  static Uri prepare(
    Uri uri,
    BrowserPrivacyShieldState state, {
    Uri? source,
  }) {
    if ((uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        BrowserPrivacyShieldRules.isSiteAllowlisted(
          (source ?? uri).host,
          state.allowlistedHosts,
        ) ||
        _hasSensitiveParameters(uri)) {
      return uri;
    }

    final target = state.antiFingerprintingEnabled
        ? BrowserPrivacyShieldRules.stripTrackingParameters(uri)
        : uri;
    final host = target.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (!state.httpsUpgradeEnabled ||
        target.scheme != 'http' ||
        state.httpFallbackHosts.contains(host) ||
        BrowserSecurityFirewall.isPrivateOrLoopbackHost(target.host)) {
      return target;
    }
    // Solo realiza upgrade síncrono si el host ya fue verificado en HttpsCapabilityCache.
    // Los hosts desconocidos se evalúan con handshake TLS real e intersticial en el guard.
    if (BrowserHttpsFirstGuard.instance.cachedCapabilitySync(host) != true) {
      return target;
    }
    return target.replace(
      scheme: 'https',
      port: target.hasPort && target.port == 80 ? null : target.port,
    );
  }

  /// Protege URLs firmadas y de autenticación incluso si el nombre va codificado.
  static bool _hasSensitiveParameters(Uri uri) {
    if (!uri.hasQuery) return false;
    try {
      return uri.queryParametersAll.keys.any((key) {
        final name = key.toLowerCase();
        return _sensitiveParameters.contains(name) ||
            name.startsWith('x-amz-') ||
            name.startsWith('x-goog-') ||
            name.startsWith('oauth_');
      });
    } on FormatException {
      return true;
    } on ArgumentError {
      return true;
    }
  }
}
