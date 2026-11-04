import '../../domain/automation_result.dart';

/// QUÉ HACE: Define los estados de salida (`RuleOutcome`) y el contenedor de
/// resultado (`RuleDispatchResult`) de la ejecución de una regla en `RuleDispatcher`.
/// CÓMO FUNCIONA: Representa de forma honesta si la acción fue un aviso local,
/// borrador retenido, envío verificado, envío aceptado sin verificación o fallo.
/// POR QUÉ: Separa los modelos de resultado del despachador para mantener cada
/// archivo por debajo de 200 líneas.
enum RuleOutcome {
  /// Acción notify completada (aviso local).
  notified,

  /// Acción draft preparada (sin envío).
  drafted,

  /// Reply VERIFICADO contra el estado real del objetivo.
  replyVerified,

  /// Reply despachado (RemoteInput aceptado) SIN verificación final del
  /// objetivo. No cuenta como éxito verificado.
  replyDispatchedUnverified,

  /// WA-MEDIA-01 — WhatsApp se abrió con el archivo+contacto+caption.
  /// La actividad se LANZÓ; el tap final de envío es del usuario.
  mediaLaunched,

  /// El caller agotó su espera; el envío pudo aterrizar o no.
  outcomeUnknown,

  /// No se ejecutó: otra regla ya intentó responder a este evento.
  ignored,

  /// Falló sin efecto irreversible (ej. acción expirada, sin remitente).
  failed,
}

class RuleDispatchResult {
  final String ruleId;
  final RuleOutcome outcome;

  /// Resultado del coordinator para `reply` (null en notify/draft/failed).
  final AutomationResult? automationResult;
  final String reason;

  /// Texto REAL que se intentó enviar (fijo de la regla o borrador LLM
  /// dinámico). Lo consume el pipeline para dedupe de eco y memoria honesta.
  final String dispatchedText;

  const RuleDispatchResult({
    required this.ruleId,
    required this.outcome,
    this.automationResult,
    this.reason = '',
    this.dispatchedText = '',
  });

  /// true si la regla llegó a ejecutar un envío posiblemente irreversible.
  bool get isReplyAttempt =>
      outcome == RuleOutcome.replyVerified ||
      outcome == RuleOutcome.replyDispatchedUnverified ||
      outcome == RuleOutcome.outcomeUnknown;
}
