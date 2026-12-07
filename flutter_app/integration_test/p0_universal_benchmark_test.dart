import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nanoai/core/services/litert_inference_adapter.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('P0 Universal: Benchmark LiteRT-LM en Hardware Real', (tester) async {
    final adapter = LiteRtInferenceAdapter();

    // 1. Sonda universal de capacidades de hardware
    final hwProfile = await adapter.getHardwareProfile();
    debugPrint('P0_HW_PROFILE: ${jsonEncode(hwProfile)}');

    // 2. Localizar modelo Qwen3 0.6B en el almacenamiento local
    final appDir = await getApplicationSupportDirectory();
    final candidatePath = '${appDir.path}/nano/models/qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm';
    final modelFile = File(candidatePath);
    expect(modelFile.existsSync(), isTrue, reason: 'El modelo LiteRT debe existir en el dispositivo');

    // 3. Inicializar motor (intenta GPU con fallback a CPU)
    final initOk = await adapter.initialize(modelPath: modelFile.path, backend: 'gpu');
    expect(initOk, isTrue, reason: 'El motor LiteRT debe inicializarse');
    debugPrint('P0_INITIALIZED: backend=${adapter.currentBackend}');

    // ── Condición A: Prompt Dinámico Actual (Cambia system en cada turno) ──
    await adapter.clearTelemetry();
    await adapter.enableTelemetry(enabled: true);

    debugPrint('P0_BENCHMARK: Iniciando Condición A (Prompt Dinámico)...');
    final startA1 = DateTime.now();
    final tokensA1 = await adapter.generateTokens(
      prompt: 'Hola',
      context: '[TIMESTAMP: 2026-11-06T15:00:00Z | BATTERY: 85%] Eres Nano, asistente local.',
      sessionId: 'bench_session_a',
      requestId: LLMEngineClient.newRequestId(),
    ).toList();
    final durA1 = DateTime.now().difference(startA1).inMilliseconds;
    final metricsA1 = adapter.lastMetrics;

    final startA2 = DateTime.now();
    await adapter.generateTokens(
      prompt: '¿Qué puedes hacer?',
      context: '[TIMESTAMP: 2026-11-06T15:00:05Z | BATTERY: 84%] Eres Nano, asistente local.',
      history: [
        {'role': 'user', 'content': 'Hola'},
        {'role': 'assistant', 'content': tokensA1.map((t) => t.content).join()},
      ],
      sessionId: 'bench_session_a',
      requestId: LLMEngineClient.newRequestId(),
    ).toList();
    final durA2 = DateTime.now().difference(startA2).inMilliseconds;
    final metricsA2 = adapter.lastMetrics;
    final telemA = await adapter.getTelemetrySummary();

    debugPrint('P0_RESULTS_A_TURN1: dur=${durA1}ms ttft=${metricsA1.ttftMs}ms tps=${metricsA1.tokensPerSec}');
    debugPrint('P0_RESULTS_A_TURN2: dur=${durA2}ms ttft=${metricsA2.ttftMs}ms tps=${metricsA2.tokensPerSec}');
    debugPrint('P0_TELEMETRY_A: ${jsonEncode(telemA)}');

    // ── Condición B: Prompt Estático Experimental (System fijo + turn context) ──
    await adapter.clearTelemetry();
    const staticSystem = 'Eres Nano, asistente local en el dispositivo.';

    debugPrint('P0_BENCHMARK: Iniciando Condición B (Prompt Estático)...');
    final startB1 = DateTime.now();
    final tokensB1 = await adapter.generateTokens(
      prompt: 'Hola',
      context: staticSystem,
      sessionId: 'bench_session_b',
      requestId: LLMEngineClient.newRequestId(),
    ).toList();
    final durB1 = DateTime.now().difference(startB1).inMilliseconds;
    final metricsB1 = adapter.lastMetrics;

    final startB2 = DateTime.now();
    await adapter.generateTokens(
      prompt: '[2026-11-06T15:00:05Z] ¿Qué puedes hacer?',
      context: staticSystem,
      history: [
        {'role': 'user', 'content': 'Hola'},
        {'role': 'assistant', 'content': tokensB1.map((t) => t.content).join()},
      ],
      sessionId: 'bench_session_b',
      requestId: LLMEngineClient.newRequestId(),
    ).toList();
    final durB2 = DateTime.now().difference(startB2).inMilliseconds;
    final metricsB2 = adapter.lastMetrics;
    final telemB = await adapter.getTelemetrySummary();
    final eventsB = await adapter.getTelemetryEvents(limit: 20);

    debugPrint('P0_RESULTS_B_TURN1: dur=${durB1}ms ttft=${metricsB1.ttftMs}ms tps=${metricsB1.tokensPerSec}');
    debugPrint('P0_RESULTS_B_TURN2: dur=${durB2}ms ttft=${metricsB2.ttftMs}ms tps=${metricsB2.tokensPerSec}');
    debugPrint('P0_TELEMETRY_B: ${jsonEncode(telemB)}');
    debugPrint('P0_EVENTS_B: ${jsonEncode(eventsB)}');

    // Reporte final estructurado
    debugPrint('=== P0 BENCHMARK EXPERIMENT COMPLETED ===');
    debugPrint('A_TURN1: TTFT=${metricsA1.ttftMs}ms TPS=${metricsA1.tokensPerSec} DUR=${durA1}ms');
    debugPrint('A_TURN2: TTFT=${metricsA2.ttftMs}ms TPS=${metricsA2.tokensPerSec} DUR=${durA2}ms');
    debugPrint('B_TURN1: TTFT=${metricsB1.ttftMs}ms TPS=${metricsB1.tokensPerSec} DUR=${durB1}ms');
    debugPrint('B_TURN2: TTFT=${metricsB2.ttftMs}ms TPS=${metricsB2.tokensPerSec} DUR=${durB2}ms');
    debugPrint('TELEMETRY_SUMMARY_A: ${jsonEncode(telemA)}');
    debugPrint('TELEMETRY_SUMMARY_B: ${jsonEncode(telemB)}');
    debugPrint('=== END P0 BENCHMARK ===');
  });
}
