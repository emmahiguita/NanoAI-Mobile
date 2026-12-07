import 'dart:io';

import 'browser_firewall_evaluation.dart';

export 'browser_firewall_evaluation.dart';

/// QUÉ HACE:
/// Inspecciona hosts y direcciones IP (IPv4 e IPv6) para bloquear por defecto loopback,
/// redes privadas RFC1918, CGNAT, link-local/metadata y puertos sensibles, permitiendo
/// excepciones efímeras por origen únicamente tras confirmación explícita del usuario.
///
/// CÓMO FUNCIONA:
/// Bloquea todo acceso privado/loopback sin aprobación previa (protección anti-SSRF) y
/// mantiene una lista en memoria de orígenes locales aprobados por sesión, excluyendo
/// siempre puertos críticos del sistema (`22`, `5037`, `5900`, `7788`, `8765`, `8800`) y `169.254/16`.
///
/// POR QUÉ:
/// Protege contra SSRF y DNS rebinding sin impedir que el desarrollador abra su propio
/// servidor `localhost` o LAN cuando lo autoriza explícitamente (< 195 líneas).
class BrowserNetworkAddressGuard {
  const BrowserNetworkAddressGuard._();

  /// Puertos del sistema y daemons internos que jamás admiten excepción web.
  static const Set<int> hardBlockedSystemPorts = {
    22,
    2222,
    5037,
    5900,
    5901,
    7788,
    8765,
    8800,
  };

  /// Incluye `8080` por defecto para bloquear acceso no autorizado al runtime local.
  static const Set<int> blockedInternalPorts = {
    ...hardBlockedSystemPorts,
    8080,
  };

  static final Set<String> _sessionApprovedLocalOrigins = <String>{};

  static String? _originKey(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if ((scheme != 'http' && scheme != 'https') || uri.host.isEmpty) return null;
    final port = uri.hasPort ? uri.port : (scheme == 'https' ? 443 : 80);
    return '$scheme://${uri.host.toLowerCase()}:$port';
  }

  /// Determina si el usuario puede autorizar temporalmente este servidor local/LAN.
  static bool canApproveLocalDevTarget(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if ((scheme != 'http' && scheme != 'https') || uri.host.isEmpty) return false;
    if (uri.hasPort && hardBlockedSystemPorts.contains(uri.port)) return false;
    if (_isCloudMetadataHost(uri.host)) return false;
    return isPrivateOrLoopbackHost(uri.host);
  }

  /// Autoriza el origen `scheme://host:port` local durante la sesión actual de la app.
  static bool approveLocalOriginForSession(Uri uri) {
    if (!canApproveLocalDevTarget(uri)) return false;
    final key = _originKey(uri);
    if (key == null) return false;
    _sessionApprovedLocalOrigins.add(key);
    return true;
  }

  static bool isLocalOriginApproved(Uri uri) {
    final key = _originKey(uri);
    return key != null && _sessionApprovedLocalOrigins.contains(key);
  }

  static void clearApprovedLocalOrigins() => _sessionApprovedLocalOrigins.clear();

  /// Evalúa un host y puerto HTTP/HTTPS contra las reglas anti-SSRF.
  static FirewallEvaluation evaluateHttpTarget(Uri uri) {
    final host = uri.host;
    if (host.isEmpty) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.unsupportedScheme,
        isAllowed: false,
        reason: 'Host vacío no permitido.',
      );
    }
    if (uri.hasPort && hardBlockedSystemPorts.contains(uri.port)) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.unsafePortBlocked,
        isAllowed: false,
        reason: 'Puerto interno sensible bloqueado por seguridad.',
      );
    }
    if (isLocalOriginApproved(uri)) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.allowed,
        isAllowed: true,
      );
    }
    if (uri.hasPort && blockedInternalPorts.contains(uri.port)) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.unsafePortBlocked,
        isAllowed: false,
        reason: 'Puerto interno sensible bloqueado por seguridad.',
      );
    }
    if (isLoopbackHost(host)) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.loopbackBlocked,
        isAllowed: false,
        reason: 'Dirección loopback local bloqueada por seguridad.',
      );
    }
    if (isPrivateNetworkHost(host)) {
      return const FirewallEvaluation(
        code: FirewallSecurityCode.privateNetworkBlocked,
        isAllowed: false,
        reason: 'Dirección de red privada bloqueada por seguridad (SSRF).',
      );
    }
    return const FirewallEvaluation(
      code: FirewallSecurityCode.allowed,
      isAllowed: true,
    );
  }

  /// Extrae los 4 bytes IPv4 cuando [ip] es IPv4 directa o IPv4-mapeada en IPv6 (`::ffff:a.b.c.d`).
  static List<int>? _extractIpv4Bytes(InternetAddress ip) {
    if (ip.type == InternetAddressType.IPv4) return ip.rawAddress;
    final raw = ip.rawAddress;
    if (raw.length == 16 &&
        raw.sublist(0, 10).every((b) => b == 0) &&
        raw[10] == 0xff &&
        raw[11] == 0xff) {
      return raw.sublist(12, 16);
    }
    return null;
  }

  static bool _isCloudMetadataHost(String host) {
    final ip = InternetAddress.tryParse(host.trim().replaceAll(RegExp(r'[\[\]]'), ''));
    if (ip == null) return false;
    final ipv4 = _extractIpv4Bytes(ip);
    return ipv4 != null && ipv4[0] == 169 && ipv4[1] == 254;
  }

  /// Detecta si el host es una dirección de loopback local (localhost, 127.0.0.1, ::1, ::, ::ffff:127.0.0.1).
  static bool isLoopbackHost(String host) {
    final cleanHost = host.trim().toLowerCase().replaceAll(RegExp(r'[\[\]]'), '');
    if (cleanHost.isEmpty) return true;
    if (cleanHost == 'localhost' ||
        cleanHost.endsWith('.localhost') ||
        cleanHost == '0.0.0.0') {
      return true;
    }
    final parsedIp = InternetAddress.tryParse(cleanHost);
    if (parsedIp != null) {
      if (parsedIp.isLoopback) return true;
      final ipv4 = _extractIpv4Bytes(parsedIp);
      if (ipv4 != null) {
        if (ipv4[0] == 0 || ipv4[0] == 127) return true;
      } else if (parsedIp.type == InternetAddressType.IPv6) {
        // Bloquea IPv6 no especificada (`::`), equivalente a `0.0.0.0`.
        if (parsedIp.rawAddress.every((b) => b == 0)) return true;
      }
    }
    return false;
  }

  /// Detecta si el host pertenece a una red privada o link-local (IPv4, IPv6 y IPv4-mapeada en IPv6).
  static bool isPrivateNetworkHost(String host) {
    final cleanHost = host.trim().toLowerCase().replaceAll(RegExp(r'[\[\]]'), '');
    if (cleanHost.isEmpty) return true;
    if (cleanHost == 'broadcasthost' || cleanHost.endsWith('.local')) return true;
    final parsedIp = InternetAddress.tryParse(cleanHost);
    if (parsedIp != null) {
      if (parsedIp.isLinkLocal || parsedIp.isMulticast) return true;
      final ipv4 = _extractIpv4Bytes(parsedIp);
      if (ipv4 != null) {
        final b0 = ipv4[0], b1 = ipv4[1];
        if (b0 == 10) return true;
        if (b0 == 172 && b1 >= 16 && b1 <= 31) return true;
        if (b0 == 192 && b1 == 168) return true;
        if (b0 == 169 && b1 == 254) return true;
        if (b0 == 100 && b1 >= 64 && b1 <= 127) return true;
      } else if (parsedIp.type == InternetAddressType.IPv6) {
        if ((parsedIp.rawAddress[0] & 0xfe) == 0xfc) return true;
      }
    }
    return false;
  }

  static bool isPrivateOrLoopbackHost(String host) =>
      isLoopbackHost(host) || isPrivateNetworkHost(host);
}
