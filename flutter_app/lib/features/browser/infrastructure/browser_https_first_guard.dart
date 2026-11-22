import 'dart:async';
import 'dart:io';

import 'browser_https_capability_cache.dart';
import 'browser_security_firewall.dart';

/// Decisión resultante de evaluar una navegación HTTP en modo HTTPS-First.
enum HttpsUpgradeDecisionType { allowHttp, upgradeToHttps, showInterstitial }

/// Resultado estructurado del sondeo TLS y consulta a `HttpsCapabilityCache`.
class HttpsProbeResult {
  final HttpsUpgradeDecisionType decision;
  final Uri targetUri;
  final String? reason;

  const HttpsProbeResult({
    required this.decision,
    required this.targetUri,
    this.reason,
  });
}

/// Motor HTTPS-First real con sondeo TLS (`SecureSocket`) y `HttpsCapabilityCache`.
///
/// QUÉ HACE:
/// - Verifica con handshake TLS real si un dominio HTTP soporta HTTPS antes de navegar.
/// - Delega el cacheo persistente por dominio a [BrowserHttpsCapabilityCache].
/// - Si TLS falla, devuelve `showInterstitial` en lugar de degradar silenciosamente a HTTP.
class BrowserHttpsFirstGuard {
  BrowserHttpsFirstGuard._();

  static final BrowserHttpsFirstGuard instance = BrowserHttpsFirstGuard._();
  static const _probeTimeout = Duration(milliseconds: 2200);

  final BrowserHttpsCapabilityCache _cache = BrowserHttpsCapabilityCache();

  /// Consulta síncrona rápida en memoria para `BrowserNavigationPrivacy.prepare`.
  bool? cachedCapabilitySync(String rawHost) => _cache.lookupSync(rawHost);

  /// Registra que un dominio cargó correctamente por HTTPS para futuros upgrades inmediatos.
  Future<void> markSupported(String rawHost) async {
    await _cache.ensureLoaded();
    _cache.put(rawHost, supported: true);
  }

  /// Evalúa una navegación `http://` con caché y handshake TLS real.
  Future<HttpsProbeResult> evaluateHttpNavigation(
    Uri httpUri, {
    required bool httpsUpgradeEnabled,
    required Set<String> approvedHttpHosts,
  }) async {
    if (!httpsUpgradeEnabled ||
        httpUri.scheme.toLowerCase() != 'http' ||
        httpUri.host.isEmpty ||
        BrowserSecurityFirewall.isPrivateOrLoopbackHost(httpUri.host)) {
      return HttpsProbeResult(
        decision: HttpsUpgradeDecisionType.allowHttp,
        targetUri: httpUri,
      );
    }

    final host = BrowserHttpsCapabilityCache.normalizeHost(httpUri.host);
    if (approvedHttpHosts.contains(host)) {
      return HttpsProbeResult(
        decision: HttpsUpgradeDecisionType.allowHttp,
        targetUri: httpUri,
      );
    }

    await _cache.ensureLoaded();
    final upgraded = _toHttpsUri(httpUri);
    final cached = _cache.lookupSync(host);
    if (cached != null) {
      return cached
          ? HttpsProbeResult(
              decision: HttpsUpgradeDecisionType.upgradeToHttps,
              targetUri: upgraded,
            )
          : HttpsProbeResult(
              decision: HttpsUpgradeDecisionType.showInterstitial,
              targetUri: httpUri,
              reason: 'El dominio no aceptó una conexión TLS válida.',
            );
    }

    final probePort = (httpUri.hasPort && httpUri.port != 80) ? httpUri.port : 443;
    final failureReason = await _probeTlsHandshake(httpUri.host, probePort);
    if (failureReason == null) {
      _cache.put(host, supported: true);
      return HttpsProbeResult(
        decision: HttpsUpgradeDecisionType.upgradeToHttps,
        targetUri: upgraded,
      );
    }

    _cache.put(host, supported: false);
    return HttpsProbeResult(
      decision: HttpsUpgradeDecisionType.showInterstitial,
      targetUri: httpUri,
      reason: failureReason,
    );
  }

  /// Ejecuta un handshake TLS puro sin descargar cuerpo HTTP y cierra el socket de inmediato.
  Future<String?> _probeTlsHandshake(String host, int port) async {
    SecureSocket? socket;
    try {
      socket = await SecureSocket.connect(host, port, timeout: _probeTimeout);
      return null;
    } on HandshakeException {
      return 'El certificado TLS del servidor es inválido o no confiable.';
    } on TlsException {
      return 'No se pudo completar el cifrado TLS con el servidor.';
    } on TimeoutException {
      return 'El servidor no respondió en el puerto seguro HTTPS ($port).';
    } on SocketException {
      return 'El servidor rechazó la conexión segura HTTPS ($port).';
    } catch (_) {
      return 'No se pudo establecer una conexión HTTPS segura.';
    } finally {
      socket?.destroy();
    }
  }

  Uri _toHttpsUri(Uri httpUri) => httpUri.replace(
        scheme: 'https',
        port: httpUri.hasPort && httpUri.port == 80 ? null : httpUri.port,
      );
}
