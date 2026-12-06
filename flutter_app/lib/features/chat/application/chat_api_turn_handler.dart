import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/chat_models.dart';
import '../../../core/providers/api_provider_service_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api_provider_service.dart';
import '../../../core/services/chat_system_prompt.dart';
import '../../../core/services/conversational/conversational_intent_matcher.dart';
import '../../../core/services/device_info.dart';
import '../../automation/engine/language/runtime_personal_live_context.dart';
import '../domain/chat_suggestion_engine.dart';
import 'chat_action_listener.dart';
import 'chat_persistent_memory.dart';
import 'chat_progressive_reveal.dart';
import 'chat_resilience_guard.dart';
import 'chat_stream_session.dart';

// QUÉ HACE:
// Gestiona el envío de turnos conversacionales hacia proveedores API externos (OpenAI, Claude, Gemini, etc.)
// inyectando contexto vivo del dispositivo (clima real, GPS, batería/hardware y memoria persistente).
//
// POR QUÉ:
// Garantiza que tanto los modelos locales como los modelos en la nube respondan con datos reales
// verificados del teléfono y activen las tarjetas interactivas de clima y mapas (< 199 líneas).
class ChatApiTurnHandler {
  const ChatApiTurnHandler();

  /// Ejecuta la llamada hacia el proveedor API con watchdog, reintento y soporte de cascada.
  Future<bool> execute({
    required Ref ref,
    required String prompt,
    List<String> imagePaths = const [],
    required List<ChatMessage> Function() getMessages,
    required ApiProviderConfig apiSettings,
    required int generationId,
    required bool Function() isMounted,
    required ChatStreamSession streamSession,
    required ChatActionListener listener,
    bool allowFallback = false,
  }) async {
    if (!apiSettings.hasApiKey) {
      if (allowFallback) return false;
      listener.onTurnError(
        'Agrega la clave de ${apiSettings.provider.label} en Skills y MCP → Conexiones → Proveedor del agente.',
      );
      return true;
    }

    final messages = getMessages();
    final previousMessages = messages.length > 1
        ? messages.sublist(0, messages.length - 1)
        : const <ChatMessage>[];

    // Excluye mensajes de error previos para no contaminar el contexto del modelo cloud.
    final history = previousMessages
        .where(
          (message) =>
              message.text.trim().isNotEmpty &&
              !(message.sender == MessageSender.ai &&
                  message.status == MessageStatus.error),
        )
        .toList(growable: false)
        .reversed
        .take(24)
        .toList(growable: false)
        .reversed
        .map(
          (message) => {
            'role': message.sender == MessageSender.user ? 'user' : 'assistant',
            'content': message.text,
          },
        )
        .toList(growable: false);

    final enrichedPrompt = await _enrichPromptWithLiveContext(
      prompt: prompt,
      previousMessages: previousMessages,
    );
    if (!streamSession.isGenerationCurrent(generationId, isMounted())) return true;

    final settings = ref.read(settingsProvider);
    final String response;
    try {
      response = await ChatResilienceGuard.instance.runWithWatchdog(
        providerKey: apiSettings.provider.name,
        isCancelled: () => !streamSession.isGenerationCurrent(generationId, isMounted()),
        action: () => ref.read(apiProviderChatServiceProvider).generate(
          prompt: enrichedPrompt,
          history: history,
          imagePaths: imagePaths,
          temperature: settings.temperature,
          maxTokens: settings.maxTokens < 32 ? 32 : settings.maxTokens,
          configOverride: apiSettings,
        ),
      );
    } catch (e) {
      if (allowFallback && ChatResilienceGuard.isRecoverableError(e)) return false;
      rethrow;
    }

    if (!streamSession.isGenerationCurrent(generationId, isMounted())) return true;
    if (response.trim().isEmpty) {
      if (allowFallback) return false;
      listener.onTurnError(
        'El proveedor ${apiSettings.provider.label} devolvió una respuesta vacía.',
      );
      return true;
    }

    final completed = await ChatProgressiveReveal.streamText(
      fullText: response,
      generationId: generationId,
      isMounted: isMounted,
      streamSession: streamSession,
      listener: listener,
    );
    if (!completed) return true;

    ChatPersistentMemory.instance.rememberTurn(
      sessionId: 'cloud_api',
      userText: prompt,
      assistantText: response,
    );
    listener.onMessageAppended(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        sender: MessageSender.ai,
        text: response,
        timestamp: DateTime.now(),
        suggestions: ChatSuggestionEngine.derive(response),
        status: MessageStatus.sent,
        source: MessageSource.model,
      ),
    );
    return true;
  }

  /// Adjunta reloj, clima real, memoria y hardware (solo si se pregunta por el equipo).
  Future<String> _enrichPromptWithLiveContext({
    required String prompt,
    required List<ChatMessage> previousMessages,
  }) async {
    final lower = prompt.toLowerCase().trim();
    final isFast =
        ConversationalIntentMatcher.isGreetingOnly(lower) ||
        ConversationalIntentMatcher.isThanks(lower) ||
        ConversationalIntentMatcher.isFarewell(lower);
    if (isFast) return prompt;

    try {
      final userHistory = previousMessages
          .where((m) => m.sender == MessageSender.user)
          .map((m) => m.text)
          .toList(growable: false);
      final live = await RuntimePersonalLiveContext().resolve(
        prompt,
        userHistory,
        scopeId: 'cloud_api',
      );
      final memory = await ChatPersistentMemory.instance.recallFor(prompt);
      final turnCtx = ChatSystemPrompt.buildTurnContext(
        now: DateTime.now(),
        device: DeviceInfo.read(),
        includeDeviceInfo: ConversationalIntentMatcher.isSystemStatusRequest(
          lower,
        ),
        ambientContext: live.block,
        memoryContext: memory,
      );
      if (turnCtx.trim().isEmpty) return prompt;
      return '$turnCtx\n\n$prompt';
    } catch (_) {
      return prompt;
    }
  }
}
