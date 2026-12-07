// QUÉ: conserva la resolución existente de referencias al historial.
// CÓMO: consulta los mismos hechos y temas, dentro de la biblioteca del resolver.
// POR QUÉ: separa esta responsabilidad sin duplicar estado ni cambiar contratos.
part of 'personal_memory_fact_resolver.dart';

extension _PersonalMemoryCoreference on PersonalMemoryFactResolver {
  /// Usa el historial y los recuerdos como posibles referentes de una pregunta.
  Future<PersonalTurnReply> _resolveCoreference(
    String userText,
    String conversationId,
    ConversationMemory? memory,
  ) async {
    final candidates = PersonalMemoryFactHelpers.extractConversationTopics(
      memory,
      currentText: userText,
    );
    final stored = await PersonalMemoryFactHelpers.findMatchingMemories(
      memorySource: _memorySource,
      conversationId: conversationId,
      query: userText,
      topics: const [],
      minScore: 0.15,
    );
    for (final m in stored.take(2)) {
      // Usa solo el valor legible, nunca la clave técnica interna de SQLite.
      final s = m.value.trim();
      if (s.isNotEmpty && !candidates.contains(s)) candidates.add(s);
    }

    if (candidates.isEmpty) {
      const ask = '¿A qué tema te refieres exactamente?';
      const opts = [
        ask,
        '¿Me recuerdas de qué estábamos hablando?',
        'Cuéntame un poco más para ubicarme bien.',
      ];
      return const PersonalTurnReply(
        text: ask,
        understanding: ConversationUnderstanding(
          intent: 'coreference_clarification',
          relation: 'corrige',
          questions: [ask],
          missingFacts: ['referente_conversacional_previo'],
          reply: ask,
          options: opts,
        ),
        suggestions: opts,
        isFast: true,
      );
    }
    if (candidates.length >= 2) {
      final t1 = PersonalMemoryFactHelpers.shortenTopic(candidates[0]);
      final t2 = PersonalMemoryFactHelpers.shortenTopic(candidates[1]);
      final ask = '¿Te refieres a lo de "$t1" o a lo de "$t2"?';
      return PersonalTurnReply(
        text: ask,
        understanding: ConversationUnderstanding(
          intent: 'coreference_disambiguation',
          relation: 'corrige',
          questions: [ask],
          reply: ask,
          options: [ask],
        ),
        suggestions: [ask],
        isFast: true,
      );
    }
    final single = PersonalMemoryFactHelpers.shortenTopic(candidates.first);
    final ask = '¿Te refieres a lo de "$single"?';
    return PersonalTurnReply(
      text: ask,
      understanding: ConversationUnderstanding(
        intent: 'coreference_clarification',
        relation: 'corrige',
        questions: [ask],
        reply: ask,
        options: [ask],
      ),
      suggestions: [ask],
      isFast: true,
    );
  }
}
