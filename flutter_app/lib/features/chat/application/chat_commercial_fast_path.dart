// chat_commercial_fast_path.dart — Enrutador de respuestas comerciales deterministas.
// QUÉ HACE: Resuelve consultas de catálogo, precios, stock, horarios y políticas sin invocar al LLM.
// CÓMO FUNCIONA: Consulta BusinessFactsStore en SQLite y valida con BusinessResponseValidator (< 120 líneas).
// POR QUÉ: Reduce la latencia a < 5 ms y elimina alucinaciones de precios (SOLID: SRP).
library;

import '../../../core/models/chat_models.dart';
import '../../automation/engine/business/business_facts.dart';
import '../../automation/engine/business/runtime/nano_business_turn_resolver.dart';
import '../../automation/engine/business/state/commercial_conversation_state.dart';
import '../../automation/engine/business/validation/business_response_validator.dart';
import '../../automation/engine/business/validation/business_validation_result.dart';
import '../domain/chat_turn_route_result.dart';

class ChatCommercialFastPath {
  final BusinessFactsStore _store;
  final NanoBusinessTurnResolver _resolver;

  const ChatCommercialFastPath({
    BusinessFactsStore store = const BusinessFactsStore(),
    NanoBusinessTurnResolver resolver = const NanoBusinessTurnResolver(),
  })  : _store = store,
        _resolver = resolver;

  Future<ChatTurnRouteResult?> tryRoute(String text) async {
    try {
      final facts = await _store.load();
      if (facts.isEmpty) return null;

      final action = _resolver.resolveHeuristicAction(
        text,
        facts,
        CommercialConversationState(
          conversationId: 'chat_internal',
          lastInteraction: DateTime.now(),
        ),
      );
      if (action == null) return null;

      final validator = BusinessResponseValidator(facts);
      final validation = validator.validate(action);

      String replyText;
      List<String> suggestions = const [];

      switch (validation) {
        case AcceptedBusinessValidation accepted:
          replyText = accepted.formattedReply;
          suggestions = accepted.suggestions;
        case RejectedBusinessValidation rejected:
          replyText = rejected.fallbackReply;
        case EscalatedBusinessValidation escalated:
          replyText = escalated.noticeToCustomer;
      }

      if (replyText.trim().isEmpty) return null;

      final message = ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        sender: MessageSender.ai,
        text: replyText,
        timestamp: DateTime.now(),
        suggestions: suggestions,
        status: MessageStatus.sent,
      );

      return ChatTurnRouteResult.completed(message);
    } catch (_) {
      return null;
    }
  }
}
