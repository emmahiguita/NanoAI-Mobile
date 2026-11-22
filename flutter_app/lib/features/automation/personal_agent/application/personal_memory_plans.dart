// QUÉ: resuelve planes y proyectos solo si existe evidencia guardada.
// CÓMO: conserva la recuperación factual y devuelve null cuando no hay datos.
// POR QUÉ: una frase fija de agenda impedía consultar el modelo conversacional.
part of 'personal_memory_fact_resolver.dart';

extension _PersonalMemoryPlans on PersonalMemoryFactResolver {
  /// Resuelve un plan con hechos vigentes. El compositor recibe el historial
  /// si faltan hechos, ya que mencionar una cita no demuestra su confirmación.
  Future<PersonalTurnReply?> _resolveAppointmentOrProject(
    String userText,
    String conversationId,
    HybridIntentPrediction pred,
  ) async {
    final matched = await PersonalMemoryFactHelpers.findMatchingMemories(
      memorySource: _memorySource,
      conversationId: conversationId,
      query: userText,
      topics: pred.extractedTopics,
      minScore: 0.25,
    );
    return matched.isEmpty ? null : _composeFromMemory(matched.first, userText);
  }
}
