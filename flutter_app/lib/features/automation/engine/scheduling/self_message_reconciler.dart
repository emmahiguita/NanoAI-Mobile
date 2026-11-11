/// Reconciliador de mensajes propios, ecos de canal y autoaprendizaje de estilo.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Centraliza la deteccion de mensajes enviados manualmente por el dueno
/// desde WhatsApp o ecos de respuestas generadas por Nano.
///
/// Logica WA-SELF-01 y WA-LEARN-01:
/// - Un eco confirmado de Nano valida el estado local sin duplicar memoria.
/// - Un mensaje manual del dueno se registra como intervencion humana y
///   se envia al servicio de autoaprendizaje si el contacto esta habilitado.
library;

import 'package:flutter/foundation.dart' show debugPrint, debugPrintStack;

import '../messaging/conversation_assignment_store.dart';
import '../messaging/conversation_memory.dart';
import '../messaging/incoming_message.dart';
import '../notifications/notification_object.dart';
import 'event_dedupe_store.dart';
import '../../personal_agent/application/personal_reply_learning_service.dart';

/// Reconciliador encargado de unificar mensajes propios y registrar aprendizaje.
class SelfMessageReconciler {
  SelfMessageReconciler({
    required EventDedupeStore dedupe,
    required ConversationMemoryStore memory,
    ConversationAssignmentStore? assignments,
    bool Function(String sender, String conversationId)? allowsStyleLearning,
  })  : _dedupe = dedupe,
        _memory = memory,
        _assignments = assignments,
        _allowsStyleLearning = allowsStyleLearning;

  final EventDedupeStore _dedupe;
  final ConversationMemoryStore _memory;
  final ConversationAssignmentStore? _assignments;
  final bool Function(String sender, String conversationId)? _allowsStyleLearning;

  /// Determina si una notificacion entrante corresponde al propio usuario.
  ///
  /// Considera remitentes comunes de eco ("Tu", "Yo", "Me", "You"),
  /// la bandera de sistema `event.isSelf`, o si el texto coincide con un
  /// despacho reciente registrado en el almacen de deduplicacion.
  bool isSelfMessage(NotificationObject event, String conversationId) {
    final senderLower = event.sender.trim().toLowerCase();
    final isExplicitSelfSender =
        senderLower == 'tú' ||
        senderLower == 'tu' ||
        senderLower == 'you' ||
        senderLower == 'yo' ||
        senderLower == 'me';
    final isKnownEcho = conversationId.isNotEmpty &&
        _dedupe.isKnownOutbound(conversationId, event.text);

    return event.isSelf || isExplicitSelfSender || isKnownEcho;
  }

  /// Reconcilia la salida propia en la memoria conversacional y el dedupe store.
  ///
  /// Si el mensaje es una intervencion manual humana (no un eco de Nano),
  /// y el aprendizaje esta permitido, se alimenta el modelo de estilo propio.
  Future<void> reconcile(
    NotificationObject event, {
    bool enableLearning = true,
  }) async {
    final message = IncomingMessage.fromNotification(event);
    final convKey = message.conversation.key;
    final convId = convKey.id;

    await _assignments?.ensureAssignment(convKey);

    if (convId.isEmpty || message.text.trim().isEmpty) return;

    final atMs = message.messageTimestamp > 0
        ? message.messageTimestamp
        : DateTime.now().millisecondsSinceEpoch;

    // Registra la confirmacion del envio en memoria y en la tabla de dedupe.
    _memory.reconcileOutbound(convId, message.text, atMs: atMs);
    _dedupe.recordVerifiedOutbound(convId, message.text, atMs: atMs);

    debugPrint(
      '[memory] salida propia observada localmente '
      'entrega=sin_confirmar textChars=${message.text.length}',
    );

    if (!enableLearning) return;

    await _attemptStyleLearning(
      event: event,
      convId: convId,
      messageText: message.text,
    );
  }

  /// WA-LEARN-01: Autoaprendizaje selectivo de estilo a partir de intervenciones manuales.
  Future<void> _attemptStyleLearning({
    required NotificationObject event,
    required String convId,
    required String messageText,
  }) async {
    final isKnownEcho = _dedupe.isKnownOutbound(convId, event.text);
    final mem = _memory.memoryFor(convId);

    // Obtener la ultima salida registrada para verificar que sea observada manual.
    final lastOutbound = mem?.entries.reversed.firstWhere(
      (e) =>
          e.kind == ConversationMemoryEntryKind.outboundObservedManual ||
          e.kind == ConversationMemoryEntryKind.outboundVerified ||
          e.kind == ConversationMemoryEntryKind.outboundDispatched,
      orElse: () => const ConversationMemoryEntry(
        kind: ConversationMemoryEntryKind.outboundVerified,
        text: '',
        atMs: 0,
      ),
    );

    final isHumanManualOutbound = !isKnownEcho &&
        lastOutbound?.kind == ConversationMemoryEntryKind.outboundObservedManual;

    final lastInbound = mem?.entries.reversed.firstWhere(
      (e) => e.kind == ConversationMemoryEntryKind.inbound,
      orElse: () => const ConversationMemoryEntry(
        kind: ConversationMemoryEntryKind.inbound,
        text: '',
        atMs: 0,
      ),
    );

    final learningAllowed = isHumanManualOutbound &&
        (_allowsStyleLearning?.call(event.sender, convId) ?? false);

    // La respuesta observada enseña estilo únicamente en su propia conversación.
    if (learningAllowed &&
        lastInbound != null &&
        lastInbound.text.trim().isNotEmpty) {
      try {
        final learned = await PersonalReplyLearningService.instance
            .learnVerifiedReply(
              incomingText: lastInbound.text.trim(),
              replyText: messageText.trim(),
              source: 'whatsapp_manual_learned',
              conversationId: convId,
            );
        debugPrint('[learning] owner outbound: ${learned.name}');
      } catch (e, stackTrace) {
        debugPrint(
          '[learning] manual reply persistence failed '
          'cause=${e.runtimeType}',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }
}
