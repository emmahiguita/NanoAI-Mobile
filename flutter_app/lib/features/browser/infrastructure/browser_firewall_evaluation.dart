// browser_firewall_evaluation.dart — Tipos semánticos de decisión del Firewall de Nano Browser.
//
// QUÉ HACE:
// Define [FirewallSecurityCode] y el valor inmutable [FirewallEvaluation] devueltos por
// [BrowserNetworkAddressGuard] y [BrowserSecurityFirewall].
//
// CÓMO FUNCIONA:
// Asocia cada veredicto de seguridad a un código auditable para logs y telemetría DevTools.
//
// POR QUÉ EXISTE:
// Desacopla los contratos de dominio de la lógica de red IP (< 50 líneas, SRP).
library;

/// Códigos de decisión y seguridad emitidos por el Firewall de Nano Browser.
enum FirewallSecurityCode {
  allowed('ALLOWED'),
  privateNetworkBlocked('PRIVATE_NETWORK_BLOCKED'),
  loopbackBlocked('LOOPBACK_BLOCKED'),
  unsafePortBlocked('UNSAFE_PORT_BLOCKED'),
  mixedContentBlocked('MIXED_CONTENT_BLOCKED'),
  blockedScheme('BLOCKED_SCHEME'),
  customScheme('CUSTOM_SCHEME'),
  externalAppRequest('EXTERNAL_APP_REQUEST'),
  unsupportedScheme('UNSUPPORTED_SCHEME');

  const FirewallSecurityCode(this.code);
  final String code;
}

/// Resultado de inspección del firewall con código semántico y motivo claro.
class FirewallEvaluation {
  const FirewallEvaluation({
    required this.code,
    required this.isAllowed,
    this.reason,
  });

  final FirewallSecurityCode code;
  final bool isAllowed;
  final String? reason;
}
