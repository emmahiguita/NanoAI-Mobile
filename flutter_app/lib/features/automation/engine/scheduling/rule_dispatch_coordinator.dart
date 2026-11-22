/// Coordinador de despacho individual de reglas con control de tasa y guardas de turno.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Extrae la ejecucion granular de cada regla matched, asegurando que:
/// - Un evento reciba a lo sumo una respuesta (prevencion de respuestas duplicadas).
/// - Se consulte el limitador de tasa antes del envio sin quemar la ventana (WA-LIVE-01).
/// - Se marque el intento en vuelo (`markReplyPending`) para frenar eventos concurrentes.
/// - Se verifique la validez continua de la regla (`isStillAllowed`) antes de despachar.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../messaging/conversation_key.dart';
import '../notifications/notification_object.dart';
import 'contact_rate_limiter.dart';
import 'event_dedupe_store.dart';
import 'notification_event_adapter.dart';
import 'rule_dispatcher.dart';
import 'rule_engine.dart';
import 'rule_registry.dart';
import 'scheduled_rule.dart';
import 'whatsapp_safety_layer.dart';

/// Coordinador responsable de evaluar y despachar una regla individual.
class RuleDispatchCoordinator {
  RuleDispatchCoordinator({
    required RuleRegistry registry,
    required RuleEngine engine,
    required RuleDispatcher dispatcher,
    required EventDedupeStore dedupe,
    required ContactRateLimiter rateLimiter,
  })  : _registry = registry,
        _engine = engine,
        _dispatcher = dispatcher,
        _dedupe = dedupe,
        _rateLimiter = rateLimiter;

  final RuleRegistry _registry;
  final RuleEngine _engine;
  final RuleDispatcher _dispatcher;
  final EventDedupeStore _dedupe;
  final ContactRateLimiter _rateLimiter;

  /// Despacha una regla individual para una notificacion validando politicas previas.
  Future<RuleDispatchResult> dispatchOne(
    ScheduledRule rule,
    NotificationObject notif,
    ConversationKey key,
    String conversationId,
    int nowMs, {
    required bool replyAttempted,
    int? conversationVersion,
  }) async {
    if (rule.action == RuleAction.reply) {
      // 1. Evitar que multiples reglas de respuesta colisionen en el mismo mensaje.
      if (replyAttempted) {
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason: 'otra regla ya intento responder a este evento',
        );
      }

      // 0. KillSwitch y Opt-Out (seguridad aditiva sin quitar funciones).
      final safety = WhatsAppSafetyLayer.instance;
      await safety.ensureLoaded();
      if (safety.isKillSwitchActive) {
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason: 'interruptor de emergencia (Kill Switch) activado',
        );
      }
      if (safety.detectOptOutPhrase(notif.text)) {
        await safety.addOptOut(notif.sender);
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason: 'contacto solicitó baja automática (Opt-Out)',
        );
      }
      if (safety.isOptedOut(notif.sender) || safety.isOptedOut(key.id)) {
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason: 'contacto excluido en lista Opt-Out',
        );
      }

      // 2. RATE-01: Verificacion de saturacion de ventana por contacto sin quemarla.
      final used = await _rateLimiter.replyCount(
        key,
        at: DateTime.fromMillisecondsSinceEpoch(nowMs),
      );
      if (used >= _rateLimiter.policy.maxRepliesPerWindow) {
        final p = _rateLimiter.policy;
        return RuleDispatchResult(
          ruleId: rule.id,
          outcome: RuleOutcome.ignored,
          reason:
              'rate limit per-contacto '
              '(max ${p.maxRepliesPerWindow}/${p.window.inMinutes}min)',
        );
      }

      // 3. Marcar intento en vuelo para poner en cooldown rafagas concurrentes.
      _dedupe.markReplyPending(conversationId, nowMs);
    }

    // 4. Ejecucion delegada con predicado de vigencia dinamica.
    final r = await _dispatcher.dispatch(
      rule,
      notif,
      capturedConversationVersion: conversationVersion,
      isStillAllowed: () =>
          _registry.persistenceHealthy &&
          _engine
              .match(
                _registry.rules,
                const NotificationEventAdapter().fromNotification(notif),
              )
              .any(
                (current) =>
                    current.id == rule.id &&
                    current.action == rule.action &&
                    current.message == rule.message &&
                    current.dynamicReply == rule.dynamicReply,
              ),
    );

    // 5. WA-LIVE-01: Solo si la respuesta aterrizo con texto real se consume cuota.
    if (r.isReplyAttempt && r.dispatchedText.isNotEmpty) {
      try {
        await _rateLimiter.recordReply(key, at: DateTime.now());
      } catch (error) {
        debugPrint('[rules] post-send rate persistence failed: $error');
      }
    }

    return r;
  }
}
