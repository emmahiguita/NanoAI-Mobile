// conversation_agent_social_routing.dart — Reglas de enrutamiento social, familiar y fallback.
//
// QUÉ HACE:
// Evalúa la fase final del enrutamiento determinista (social casual corto, risa,
// reacciones sociales, menciones familiares con verbo de presencia y relación registrada).
//
// CÓMO FUNCIONA:
// Recibe el texto del turno, sus tokens normalizados y las trazas acumuladas, devolviendo
// un [ConversationAgentRouting] sin dependencias circulares con el enrutador principal.
//
// POR QUÉ EXISTE:
// Mantiene `conversation_agent_role.dart` por debajo de 200 líneas (SRP).
part of 'conversation_agent_role.dart';

/// Resuelve el enrutamiento cuando el turno no corresponde a soporte ni intención comercial.
ConversationAgentRouting _routeSocialOrGeneral({
  required String messageText,
  required Set<String> tokens,
  required List<String> reasons,
  required bool hasRelationship,
  required bool commercialIntent,
  required bool hasPendingQuestion,
  required bool explicitProduct,
}) {
  if (hasPendingQuestion &&
      tokens.isNotEmpty &&
      tokens.length <= 3 &&
      !commercialIntent) {
    if (explicitProduct) {
      reasons.add('elección de producto respondiendo la pregunta pendiente');
      return ConversationAgentRouting(
        role: ConversationAgentRole.sales,
        reasons: reasons,
        commercialIntent: commercialIntent,
      );
    }
    reasons.add('respuesta a la pregunta pendiente de Nano');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
      pendingReply: true,
    );
  }
  final allCasual =
      tokens.isNotEmpty &&
      tokens.length <= 3 &&
      tokens.every(
        (t) => greetingTokens.contains(t) || socialCasualTokens.contains(t),
      );
  if (allCasual) {
    reasons.add('social casual corto');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
    );
  }

  if (isLooseLaughterMessage(messageText)) {
    reasons.add('risa (patrón desordenado)');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
    );
  }

  if (tokens.any(socialReactionTokens.contains)) {
    reasons.add('reacción social (continuación)');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
    );
  }

  final familyMention =
      tokens.any(familyTokens.contains) && tokens.any(presenceVerbs.contains);
  if (familyMention) {
    reasons.add('familia del dueño con verbo de presencia');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
    );
  }

  if (hasRelationship) {
    reasons.add('relación registrada sin señal comercial');
    return ConversationAgentRouting(
      role: ConversationAgentRole.personal,
      reasons: reasons,
      commercialIntent: commercialIntent,
    );
  }

  reasons.add('sin señales específicas');
  return ConversationAgentRouting(
    role: ConversationAgentRole.general,
    reasons: reasons,
    commercialIntent: commercialIntent,
  );
}
