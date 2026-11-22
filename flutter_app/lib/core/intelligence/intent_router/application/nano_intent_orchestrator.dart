import 'package:nanoai/core/execution_graph/nano_execution_graph.dart';
import 'package:nanoai/core/services/cactus_inference_adapter.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import '../domain/nano_intent_domain.dart';
import '../domain/nano_needle_result.dart';
import 'nano_domain_router.dart';
import 'nano_needle_llm_extractor.dart';
import 'nano_safety_gateway.dart';

/// Resultado completo del pipeline de orquestación de intenciones.
class OrchestrationOutcome {
  const OrchestrationOutcome({
    required this.domain,
    required this.needleResult,
    required this.decision,
    this.deterministicAnswer,
  });

  final NanoIntentDomain domain;
  final NanoNeedleResult needleResult;
  final GatewayDecision? decision;
  final String? deterministicAnswer;

  bool get isHandledDeterministically => deterministicAnswer != null;
}

/// Orquestador universal de intenciones de Nano Mobile (Fase 5).
///
/// Implementa la regla: "Needle interpreta, NanoRuntime autoriza, los motores ejecutan".
class NanoIntentOrchestrator {
  NanoIntentOrchestrator({
    NanoSafetyGateway? safetyGateway,
    NanoExecutionBus? bus,
    LLMEngineClient? engine,
    NanoNeedleLlmExtractor? llmExtractor,
  }) : _safetyGateway = safetyGateway ?? const NanoSafetyGateway(),
       _bus = bus ?? NanoExecutionBus.instance,
       _engine = engine,
       _llmExtractor = llmExtractor ?? const NanoNeedleLlmExtractor();

  final NanoSafetyGateway _safetyGateway;
  final NanoExecutionBus _bus;
  final LLMEngineClient? _engine;
  final NanoNeedleLlmExtractor _llmExtractor;

  /// Procesa una orden del usuario a través del pipeline seguro.
  /// Si se pasa [engine], prioriza inferencia real de tool-calling sobre el motor activo.
  Future<OrchestrationOutcome> processUserPrompt(
    String prompt, {
    String? executionId,
    LLMEngineClient? engine,
  }) async {
    final execId = executionId ?? 'exec-${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    // 1. Notifica al bus el inicio de interpretación del usuario
    _bus.publish(NanoNodeStartedEvent(
      executionId: execId,
      timestamp: now,
      nodeId: 'user-input',
      title: prompt,
      type: NanoNodeType.user,
    ));

    // 2. Clasifica el dominio funcional para acotar el catálogo
    final domain = NanoDomainRouter.routeDomain(prompt);

    // 3. Extrae llamadas con el motor LLM activo o respaldo determinista para el dominio acotado
    final needle = await _executeNeedleInference(prompt, domain, engine: engine);

    if (needle.isEmpty) {
      _bus.publish(NanoNodeCompletedEvent(
        executionId: execId,
        timestamp: DateTime.now(),
        nodeId: 'user-input',
        summary: 'Sin llamadas a herramientas (conversación general)',
      ));
      return OrchestrationOutcome(
        domain: domain,
        needleResult: needle,
        decision: null,
      );
    }

    // 4. Evalúa la primera herramienta extraída en el Safety Gateway
    final firstCall = needle.functionCalls.first;
    final toolName = firstCall['name'] as String? ?? 'unknown';
    final decision = _safetyGateway.evaluate(
      toolName: toolName,
      confidence: needle.confidence,
    );

    // 5. Publica en el bus de ejecución para visualización reactiva
    final targetType = ToolCallExecutionAdapter.resolveTargetType(toolName);
    _bus.publish(NanoSequenceMessageEvent(
      executionId: execId,
      timestamp: DateTime.now(),
      fromType: NanoNodeType.agent,
      toType: targetType,
      label: 'Intención: $toolName (${(needle.confidence * 100).toStringAsFixed(0)}%)',
      detail: decision.reason,
      status: decision.isAllowedWithoutConfirmation
          ? NanoNodeStatus.running
          : NanoNodeStatus.waitingApproval,
    ));

    return OrchestrationOutcome(
      domain: domain,
      needleResult: needle,
      decision: decision,
    );
  }

  /// Ejecuta inferencia real sobre Cactus Needle 3 (si `cactus` + `needle3.cact` están
  /// listos) o sobre el motor LLM activo sin simulación ni heurísticas falsas.
  Future<NanoNeedleResult> _executeNeedleInference(
    String prompt,
    NanoIntentDomain domain, {
    LLMEngineClient? engine,
  }) async {
    final allowedTools = domain.toolIdentifiers;
    if (allowedTools.isNotEmpty && await CactusInferenceAdapter.instance.isReady()) {
      final cactusRes = await CactusInferenceAdapter.instance.extractTools(
        prompt: prompt,
        tools: [
          for (final id in allowedTools)
            {
              'name': id,
              'description': 'Ejecuta la herramienta $id en Nano Mobile',
              'parameters': {
                'type': 'object',
                'properties': <String, dynamic>{
                  'contact': {'type': 'string'},
                  'text': {'type': 'string'},
                  'url': {'type': 'string'},
                  'query': {'type': 'string'},
                  'command': {'type': 'string'},
                  'path': {'type': 'string'},
                  'selector': {'type': 'string'},
                  'package': {'type': 'string'},
                },
              },
            },
        ],
      );
      if (cactusRes != null && !cactusRes.isEmpty) return cactusRes;
    }
    final realResult = await _llmExtractor.extract(
      prompt: prompt,
      domain: domain,
      engine: engine ?? _engine,
    );
    if (realResult != null) return realResult;
    return const NanoNeedleResult(
      functionCalls: [],
      confidence: 0.0,
      latencyMs: 0,
      peakRamMb: 0.0,
      isOffline: true,
    );
  }
}
