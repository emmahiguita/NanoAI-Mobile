part of 'chat_inference_coordinator.dart';

/// QUÉ: prepara evidencia y crea el mensaje final sin duplicar la ejecución de tools.
/// CÓMO: desacopla el System Prompt inmutable del contexto efímero del turno.
/// POR QUÉ: evita que LiteRT-LM destruya la sesión en GPU por cambios de hora/batería.
extension _ChatInferenceContext on ChatInferenceCoordinator {
  Future<({String systemPrompt, String turnContext})> _buildTurnSystemAndContext({
    required String text,
    required List<ChatMessage> history,
    required String activeModel,
    required String sessionId,
    required String memoryContext,
  }) async {
    final lower = text.toLowerCase().trim();
    // 1. FAST PATH: Saludos, agradecimientos o confirmaciones cotidianas.
    // Responde instantáneamente sin llamadas a LiveContext, MCP ni catálogo de herramientas.
    final isFast = ConversationalIntentMatcher.isGreetingOnly(lower) ||
        ConversationalIntentMatcher.isThanks(lower) ||
        ConversationalIntentMatcher.isFarewell(lower);

    // 2. DEEP PATH: Requiere herramientas MCP / Linux / automatización explícita.
    final needsTools = !isFast && ChatContextBuilder.requiresToolCatalog(text);

    // 3. CONTEXT PATH: Consulta conversacional normal con resolución de evidencia viva si aplica.
    final contexts = isFast
        ? const ['', '', null, '']
        : await Future.wait<Object?>([
            needsTools ? mcpContextFor?.call(text) ?? Future.value('') : Future.value(''),
            skillContextFor?.call(text) ?? Future.value(''),
            RuntimePersonalLiveContext().resolve(
              text,
              history
                  .where((message) => message.sender == MessageSender.user)
                  .map((message) => message.text)
                  .toList(),
              scopeId: 'internal|$sessionId',
            ),
            ChatPersistentMemory.instance.recallFor(text),
          ]);
    final liveEvidence = contexts[2] as PersonalLiveEvidence?;
    final persistentMemory = (contexts[3] as String?) ?? '';
    final combinedMemory = [
      if (memoryContext.trim().isNotEmpty) memoryContext.trim(),
      if (persistentMemory.trim().isNotEmpty) persistentMemory.trim(),
    ].join('\n');

    // System Prompt canónico y estable: no incluye hora, batería, memoria ni tools dinámicas
    // que invaliden la sesión de GPU o el KV-cache entre turnos de la misma conversación.
    // En saludos/agradecimientos (`isFast`), omite el bloque de herramientas para reducir TTFT.
    final systemPrompt = ChatSystemPrompt.build(
      registry: tools.registry,
      modelName: activeModel,
      includeTools: !isFast,
    );

    // Contexto del turno efímero: viaja dentro de <CONTEXTO DEL TURNO> para que
    // el modelo conozca reloj, batería, memoria viva y skills, pero LiteRT-LM lo purgue del historial.
    final turnContext = ChatSystemPrompt.buildTurnContext(
      now: DateTime.now(),
      device: DeviceInfo.read(),
      ambientContext: liveEvidence?.block ?? '',
      memoryContext: combinedMemory,
      mcpContext: (contexts[0] as String?) ?? '',
      skillContext: (contexts[1] as String?) ?? '',
    );

    return (systemPrompt: systemPrompt, turnContext: turnContext);
  }

  // Solo convierte salida real; no fabrica mensajes ni corrige slang con plantillas.
  ChatMessage? _completedMessage(String text, double? tps) {
    final clean = StreamSanitizer.sanitize(text);
    if (clean.trim().isEmpty || !PersonalLanguagePolicy.accepts(clean)) {
      return null;
    }
    return ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      sender: MessageSender.ai,
      text: clean,
      timestamp: DateTime.now(),
      tps: tps,
      suggestions: ChatSuggestionEngine.derive(clean),
      status: MessageStatus.sent,
    );
  }

  List<InferenceMediaInput> _extractMediaInputs(List<ChatAttachment> attachments) =>
      attachments
          .where((a) => a.kind == ChatAttachmentKind.photo && (a.mediaPath?.trim().isNotEmpty ?? false))
          .map((a) => InferenceMediaInput(type: 'image', path: a.mediaPath!.trim()))
          .toList(growable: false);
}
