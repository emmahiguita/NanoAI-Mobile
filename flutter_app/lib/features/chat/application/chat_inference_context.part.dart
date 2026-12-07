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

    // 3. CONTEXT PATH: Enriquecimiento paralelo con presupuesto estricto (350 ms)
    // para que ningún proveedor auxiliar bloquee el primer token de respuesta.
    const enrichBudget = Duration(milliseconds: 350);
    final contexts = isFast
        ? const ['', '', null, '']
        : await Future.wait<Object?>([
            needsTools
                ? (mcpContextFor?.call(text) ?? Future.value(''))
                    .timeout(const Duration(milliseconds: 800), onTimeout: () => '')
                : Future.value(''),
            (skillContextFor?.call(text) ?? Future.value(''))
                .timeout(enrichBudget, onTimeout: () => ''),
            Future<PersonalLiveEvidence?>.value(
              RuntimePersonalLiveContext().resolve(
                text,
                history
                    .where((message) => message.sender == MessageSender.user)
                    .map((message) => message.text)
                    .toList(),
                scopeId: 'internal|$sessionId',
              ),
            ).timeout(enrichBudget, onTimeout: () => null),
            ChatPersistentMemory.instance
                .recallFor(text)
                .timeout(enrichBudget, onTimeout: () => ''),
          ]);
    final liveEvidence = contexts[2] as PersonalLiveEvidence?;
    final persistentMemory = (contexts[3] as String?) ?? '';
    final combinedMemory = [
      if (memoryContext.trim().isNotEmpty) memoryContext.trim(),
      if (persistentMemory.trim().isNotEmpty) persistentMemory.trim(),
    ].join('\n');

    // System Prompt canónico y estable: solo inyecta catálogo de herramientas
    // cuando la consulta pertenece a dominios de herramientas (`needsTools`).
    final systemPrompt = ChatSystemPrompt.build(
      registry: tools.registry,
      modelName: activeModel,
      includeTools: needsTools,
    );

    // Contexto efímero silencioso (`[META]`): solo agrega métricas de hardware
    // si el usuario preguntó por el estado del dispositivo.
    final turnContext = isFast
        ? ''
        : ChatSystemPrompt.buildTurnContext(
            now: DateTime.now(),
            device: DeviceInfo.read(),
            includeDeviceInfo: ConversationalIntentMatcher.isSystemStatusRequest(lower),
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
