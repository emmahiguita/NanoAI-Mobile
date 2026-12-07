/// QUÉ HACE:
/// Enruta deterministamente turnos de usuario evaluando herramientas locales,
/// comandos Linux, flujos cacheados, orquestación Needle 3 y el Cerebro Universal.
///
/// CÓMO FUNCIONA:
/// Prioriza cancelaciones, llamadas `@`, comandos Linux, orquestación Needle 3 (Cactus),
/// mensajería nativa, descomposición semántica y flujos cacheados antes del LLM generativo.
///
/// POR QUÉ:
/// Reserva las respuestas generativas al modelo seleccionado y despacha las
/// operaciones de herramientas y mensajería de forma verificable y soberana.
library;

import 'package:nanoai/features/automation/application/automation_coordinator.dart';
import 'package:nanoai/features/automation/application/automation_feedback_presenter.dart';
import 'package:nanoai/features/automation/engine/execution/agent_tool_dispatcher.dart';
import 'package:nanoai/features/automation/engine/planning/linux_voice_command_parser.dart';
import 'package:nanoai/features/automation/engine/universal/universal_instruction_contract.dart';
import 'package:nanoai/features/automation/engine/universal/universal_instruction_parser.dart';

import '../../browser_ai/application/browser_ai_gateway.dart';
import 'chat_commercial_fast_path.dart';
import 'chat_control_intent.dart';
import 'chat_image_fast_path.dart';
import 'chat_location_fast_path.dart';
import 'chat_weather_radar_fast_path.dart';
import 'chat_messaging_turn_router.dart';
import 'chat_needle_turn_router.dart';
import 'chat_turn_pipeline_executor.dart';
import 'chat_video_fast_path.dart';
import 'chat_voice_action_interceptor.dart';
import 'web_ai_turn_router.dart';
import '../domain/chat_context_builder.dart';
import '../domain/chat_memory_tools.dart';

import '../../../core/models/chat_models.dart';
import '../../../core/services/llm_engine_client.dart';
import '../../database/application/data_chat_command_router.dart';
import '../domain/chat_turn_route_result.dart';

class ChatTurnRouter {
  final ChatTurnPipelineExecutor _pipeline = const ChatTurnPipelineExecutor();

  const ChatTurnRouter();

  Future<ChatTurnRouteResult> tryRoute({
    required String text,
    required AutomationCoordinator coordinator,
    required bool engineOnline,
    required String? activeModelPath,
    required String? lastLinuxFilePath,
    String? lastVideoPath,
    bool preferConfiguredApi = false,
    bool hasAttachments = false,
    List<ChatMessage> chatHistory = const [],
    BrowserAiGateway? browserAiGateway,
    LLMEngineClient? engine,
  }) async {
    // 0. Consultas directas a Web AI (ChatGPT, DeepSeek, etc.)
    if (browserAiGateway != null) {
      final webAiRes = await const WebAiTurnRouter().tryRoute(text: text, gateway: browserAiGateway);
      if (webAiRes != null) return webAiRes;
    }

    // 1. Cancelación determinista inmediata
    if (ChatControlIntent.isCancellation(text)) {
      coordinator.cancelCurrent();
      return ChatTurnRouteResult.completed(
        ChatMessage(id: DateTime.now().microsecondsSinceEpoch.toString(), sender: MessageSender.ai, text: ChatControlIntent.cancellationReply(text), timestamp: DateTime.now()),
      );
    }

    // 1.1 Datos locales: solo responde cuando una operación SQLite real coincide.
    final dataCommand = await const DataChatCommandRouter().tryRoute(text);
    if (dataCommand != null) return dataCommand;

    // 1.2 Fast Path Comercial: resuelve catálogo, precios, stock, horarios y políticas sin invocar LLM
    try {
      final commercialRes = await const ChatCommercialFastPath().tryRoute(text);
      if (commercialRes != null) return commercialRes;
    } catch (_) {}

    // 1.3 Fast Path Ubicación GPS real ("¿dónde estoy?", "mi ubicación") con tarjeta de mapa
    final locationRes = await const ChatLocationFastPath().tryRoute(text);
    if (locationRes != null) return locationRes;

    // 1.3.1 Fast Path Radar meteorológico in-app (evita desvío a /browser)
    final radarRes = await const ChatWeatherRadarFastPath().tryRoute(text);
    if (radarRes != null) return radarRes;

    // 1.4 Fast Path Imágenes (generación IA y búsqueda fotográfica real)
    final imageRes = await const ChatImageFastPath().tryRoute(text);
    if (imageRes != null) return imageRes;

    const chatMemory = ChatMemoryTools();
    if (chatMemory.isMemoryCommand(text)) {
      final previousTurns = const ChatContextBuilder().historyBeforeCurrentUser(chatHistory, text);
      final memoryReply = chatMemory.resolveCommand(input: text, history: previousTurns);
      if (memoryReply != null) {
        return ChatTurnRouteResult.completed(memoryReply);
      }
    }

    // 2. Edición de video local por prompt (`@video …` o «recorta el video…»).
    final videoRes = await const ChatVideoFastPath().tryRoute(
      text: text,
      lastVideoPath: lastVideoPath,
    );
    if (videoRes != null) return videoRes;

    // 2.1 Comandos `@` directos
    if (AgentToolDispatcher.isToolCommand(text)) {
      final result = await coordinator.runCommand(text);
      return ChatTurnRouteResult.completed(
        ChatMessage(id: DateTime.now().microsecondsSinceEpoch.toString(), sender: MessageSender.ai, text: automationUserFacingReason(result), timestamp: DateTime.now(), status: MessageStatus.sent),
      );
    }

    // 3. Comandos Linux deterministas
    final linuxCmd = const LinuxVoiceCommandParser().parse(text, lastFilePath: lastLinuxFilePath);
    if (linuxCmd != null) {
      return _pipeline.executeLinux(text: text, linuxCmd: linuxCmd, coordinator: coordinator, lastLinuxFilePath: lastLinuxFilePath);
    }

    // 3.05 Órdenes directas de apps y dispositivo (ej. "abre WhatsApp", "abre Telegram").
    final directAction = await ChatVoiceActionInterceptor.tryHandle(text);
    if (directAction != null) {
      return ChatTurnRouteResult.completed(
        ChatMessage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          sender: MessageSender.ai,
          text: directAction,
          timestamp: DateTime.now(),
          status: MessageStatus.sent,
        ),
      );
    }

    // 3.1 Orquestación Real Needle 3 + Safety Gateway (WhatsApp, Telegram, Instagram, Browser)
    final needleRes = await const ChatNeedleTurnRouter().tryRoute(
      text: text,
      coordinator: coordinator,
      engine: engine,
    );
    if (needleRes != null) return needleRes;

    // 3.2 Mensajería determinista de respaldo
    final messagingRes = await const ChatMessagingTurnRouter().tryRoute(
      text: text,
      coordinator: coordinator,
    );
    if (messagingRes != null) return messagingRes;

    // 4. Cerebro Universal: Instrucciones compuestas multidominio
    final contract = const UniversalInstructionParser().parse(text: text, lastLinuxFilePath: lastLinuxFilePath);
    if (contract.executionMode != InstructionExecutionMode.conversationalOnly && contract.obligations.length >= 2) {
      return _pipeline.executeUniversal(contract: contract);
    }

    // 5. Flujos verificados en caché y catálogo cross-app
    final cached = await _pipeline.tryCachedFlows(text: text, coordinator: coordinator);
    if (cached != null) return cached;

    // Un turno conversacional no se contesta con plantillas: sigue hacia el motor real.
    // ensureReady carga el modelo elegido aunque aún esté dormido.
    if (preferConfiguredApi || activeModelPath?.trim().isNotEmpty == true) {
      return const ChatTurnRouteResult.notHandled();
    }
    // Sin modelo local/API, ChatSendUseCase intenta Browser AI y muestra su error real.
    return const ChatTurnRouteResult.notHandled();
  }
}
