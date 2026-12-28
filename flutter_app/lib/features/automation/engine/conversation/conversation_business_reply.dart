// conversation_business_reply.dart
//
// QUÉ HACE:
// Conecta las notificaciones entrantes de WhatsApp, WhatsApp Business y Telegram
// con el motor comercial de Nano Negocios.
//
// CÓMO FUNCIONA:
// Resuelve primero hechos editables (`BusinessConversationResolver`) y luego aplica
// políticas, validación, traspaso humano y pedidos borrador en `NanoBusinessRuntime`.
//
// POR QUÉ EXISTE:
// Mantiene una sola tubería comercial con deduplicación real por `eventId`.
part of 'conversation_reply_composer.dart';

extension _ConversationBusinessReply on RuntimeConversationReplyComposer {
  Future<({bool handled, ConversationDraftResult? draft})>
  _resolveBusinessTurn({
    required NotificationObject notification,
    required String conversationId,
    required String fullText,
    required String eventId,
    required BusinessFacts facts,
    required ConversationDecisionContext context,
  }) async {
    final factual = (_businessResolver ?? const BusinessConversationResolver())
        .resolve(
          message: fullText,
          facts: facts,
          tone: _toneSource?.call() ?? const ToneProfile(),
        );
    // Si la notificación trae evidencia multimedia (PDF/documento/imagen) o la
    // consulta no encajó en ningún hecho directo ni acción de carrito, permite
    // que el motor contextual redacte y conserva el resolver comercial como fallback.
    final hasMultimediaEvidence = notification.interpretableText.contains(
      '<EVIDENCIA MULTIMEDIA',
    );
    if (hasMultimediaEvidence) {
      return (handled: false, draft: null);
    }
    final runtime = _businessRuntime ?? NanoBusinessRuntime(facts: facts);
    final pkg = notification.packageName.toLowerCase();
    final channel = pkg.contains('w4b')
        ? 'whatsapp_business'
        : pkg.contains('telegram')
        ? 'telegram'
        : 'whatsapp';
    final result = await runtime.processTurn(
      eventId: eventId,
      conversationId: conversationId,
      incomingText: fullText,
      factualReply: factual,
      channel: channel,
      customerName: notification.title,
    );
    // Un duplicado es un turno atendido, no una invitación a generar otro envío.
    if (result?.isDuplicate == true) return (handled: true, draft: null);
    if (result == null || result.replyText.isEmpty) {
      return (handled: false, draft: null);
    }
    final understanding = ConversationUnderstanding(
      reply: result.replyText,
      intent: 'business_commercial',
      requiresAction:
          result.isEscalatedToHuman ||
          result.requiresConfirmation ||
          !facts.profile.autoReply,
      options: result.suggestions,
    );
    return (
      handled: true,
      draft: _packReply(
        result.replyText,
        understanding,
        result.suggestions,
        context,
        conversationId,
        false,
        userText: notification.text,
      ),
    );
  }
}
