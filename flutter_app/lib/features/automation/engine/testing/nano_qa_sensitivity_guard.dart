// nano_qa_sensitivity_guard.dart — Reglas HITL de seguridad para automatización QA y agéntica.
//
// QUÉ HACE:
// Evalúa cada [NanoQaStep] antes de ejecutarse para detectar interacciones críticas:
// pagos, compras, borrados irreversibles, envíos de mensajes y apps bancarias/billeteras.
//
// CÓMO FUNCIONA:
// Inspecciona `step.action`, `step.target`, `step.value` y el paquete/bundle activo
// usando patrones normalizados; si dispara una regla, devuelve un [NanoSensitivityHit]
// para pausar la ejecución y pedir confirmación explícita al usuario (HITL).
//
// POR QUÉ EXISTE:
// Previene acciones destructivas o financieras no deseadas tanto en Android como en iOS
// compartiendo una sola política determinista (< 130 líneas, SRP).
library;

import 'nano_qa_models.dart';

/// Callback HITL que solicita autorización al usuario antes de un paso sensible.
typedef NanoSensitivityConfirmCallback = Future<bool> Function(
  NanoQaStep step,
  NanoSensitivityHit hit,
);

/// Categoría de riesgo detectada antes de ejecutar un paso UI.
enum NanoSensitivityCategory {
  payment,
  deletion,
  messagingSend,
  bankingApp,
  credentialInput,
}

/// Resultado estructurado de una regla de seguridad activada.
final class NanoSensitivityHit {
  const NanoSensitivityHit({
    required this.category,
    required this.reason,
    required this.matchedToken,
  });

  final NanoSensitivityCategory category;
  final String reason;
  final String matchedToken;
}

/// Evaluador puro de reglas de seguridad previas a la ejecución de pasos UI.
abstract final class NanoQaSensitivityGuard {
  static const _paymentTokens = <String>[
    'pagar',
    'pay',
    'comprar',
    'buy',
    'suscribir',
    'subscribe',
    'transferir',
    'transfer',
    'confirmar pago',
    'checkout',
    'enviar dinero',
  ];

  static const _deleteTokens = <String>[
    'eliminar',
    'borrar',
    'delete',
    'remove account',
    'eliminar cuenta',
    'restablecer fábrica',
    'factory reset',
  ];

  static const _sendTokens = <String>[
    'enviar',
    'send',
    'publicar',
    'post',
    'llamar',
    'call',
  ];

  static const _bankingPackages = <String>[
    'bancolombia',
    'nequi',
    'daviplata',
    'nu.',
    'nubank',
    'bbva',
    'santander',
    'paypal',
    'wallet',
    'binance',
    'mercadopago',
  ];

  /// Devuelve un [NanoSensitivityHit] si [step] requiere confirmación humana, o `null` si es seguro.
  static NanoSensitivityHit? evaluate(
    NanoQaStep step, {
    String activePackage = '',
    Set<String> extraSensitivePackages = const {},
  }) {
    final pkg = activePackage.trim().toLowerCase();
    final target = step.target.trim().toLowerCase();
    final value = step.value.trim().toLowerCase();

    if (_isInteractiveAction(step.action)) {
      final bankMatch = _matchBankingPackage(pkg, extraSensitivePackages);
      if (bankMatch != null) {
        return NanoSensitivityHit(
          category: NanoSensitivityCategory.bankingApp,
          reason: 'Interacción dentro de app financiera/sensible ($bankMatch).',
          matchedToken: bankMatch,
        );
      }
    }

    if (step.action == NanoQaAction.typeText &&
        (target.contains('clave') || target.contains('password') || value.contains('{{clave_'))) {
      return const NanoSensitivityHit(
        category: NanoSensitivityCategory.credentialInput,
        reason: 'Ingreso de credencial o contraseña en campo protegido.',
        matchedToken: 'credential',
      );
    }

    if (step.action == NanoQaAction.tapText ||
        step.action == NanoQaAction.tapById ||
        step.action == NanoQaAction.submitInput) {
      final hay = '$target $value';
      for (final token in _paymentTokens) {
        if (_containsWord(hay, token)) {
          return NanoSensitivityHit(
            category: NanoSensitivityCategory.payment,
            reason: 'Posible acción de pago o compra detectada ("$token").',
            matchedToken: token,
          );
        }
      }
      for (final token in _deleteTokens) {
        if (_containsWord(hay, token)) {
          return NanoSensitivityHit(
            category: NanoSensitivityCategory.deletion,
            reason: 'Acción destructiva o de borrado detectada ("$token").',
            matchedToken: token,
          );
        }
      }
      for (final token in _sendTokens) {
        if (target == token) {
          return NanoSensitivityHit(
            category: NanoSensitivityCategory.messagingSend,
            reason: 'Acción de envío o llamada externa detectada ("$token").',
            matchedToken: token,
          );
        }
      }
    }
    return null;
  }

  static bool _isInteractiveAction(NanoQaAction action) =>
      action == NanoQaAction.tapText ||
      action == NanoQaAction.tapById ||
      action == NanoQaAction.tapAt ||
      action == NanoQaAction.longPress ||
      action == NanoQaAction.typeText ||
      action == NanoQaAction.submitInput;

  static String? _matchBankingPackage(String pkg, Set<String> extra) {
    if (pkg.isEmpty) return null;
    for (final p in extra) {
      final norm = p.trim().toLowerCase();
      if (norm.isNotEmpty && pkg.contains(norm)) return norm;
    }
    for (final p in _bankingPackages) {
      if (pkg.contains(p)) return p;
    }
    return null;
  }

  static bool _containsWord(String haystack, String token) {
    if (!haystack.contains(token)) return false;
    final escaped = RegExp.escape(token);
    return RegExp('(^|[^a-z0-9])$escaped([^a-z0-9]|\$)').hasMatch(haystack);
  }
}
