/// Tipos base e interfaz del ledger de idempotencia (`EventDedupeStore`).
///
/// Garantiza que un mensaje lógico entrante dispare como máximo un intento
/// de respuesta potencialmente irreversible mediante tres barreras:
/// 1. Deduplicación por `eventId` dentro del TTL.
/// 2. Anti-bounceback contra ecos de nuestras propias respuestas.
/// 3. Cooldown por conversación (incluyendo envíos en vuelo).
library;

/// Veredicto de la puerta de deduplicación para un evento entrante.
enum DedupeVerdict {
  /// Primer contacto del evento y sin condición que bloquee: puede despachar.
  proceed,

  /// El evento ya se vio dentro del TTL (o falló hace menos del backoff).
  duplicate,

  /// El texto coincide con un envío reciente de esta conversación (eco propio).
  bounceback,

  /// La conversación está en cooldown tras un intento de respuesta reciente.
  cooldown,
}

/// Estados del ledger de eventos entrantes (auditoría honesta por evento).
enum DedupeEventState {
  queued,
  reserved,
  replyVerified,
  replyDispatched,
  outcomeUnknown,
  failed,
  ignored,
  notified,
  drafted,
}

/// Normaliza texto para comparar ecos y envíos recientes (`trim` + minúsculas).
String normalizeDedupeText(String raw) => raw.trim().toLowerCase();

/// Ventanas temporales y topes por defecto de [EventDedupeStore].
abstract final class DedupePolicyDefaults {
  static const int ttlMs = Duration.millisecondsPerDay;
  static const int cooldownMs = 5000;
  static const int bouncebackMs = 180000;
  static const int pendingReplyTtlMs = 600000;
  static const int failedBackoffMs = 30000;
  static const int eventCap = 800;
  static const int outboundCap = 30;
}

/// Contrato síncrono en memoria con persistencia serializada best-effort.
abstract interface class EventDedupeStore {
  /// Hidrata el estado persistido una sola vez al iniciar el provider.
  Future<void> load();

  /// Espera a que terminen todas las escrituras pendientes antes de despachar.
  Future<void> flush();

  /// Decide y reserva el evento de forma síncrona según id, eco y cooldown.
  DedupeVerdict reserve(
    String eventId, {
    required String conversationId,
    required String text,
    required int atMs,
    bool eventOnly = false,
  });

  /// Marca un intento en vuelo transitorio para bloquear ráfagas concurrentes.
  void markReplyPending(String conversationId, int atMs);

  /// Registra el estado terminal de un evento reservado y libera su pending.
  void record(
    String eventId,
    DedupeEventState state, {
    required int atMs,
    String reason = '',
  });

  /// Registra un texto enviado para detectar su eco posterior (anti-bounceback).
  void recordVerifiedOutbound(
    String conversationId,
    String text, {
    required int atMs,
  });

  /// Indica si [text] coincide con un envío reciente conocido de [conversationId].
  bool isKnownOutbound(String conversationId, String text);
}
