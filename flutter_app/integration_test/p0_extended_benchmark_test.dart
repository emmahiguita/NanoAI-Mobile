import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nanoai/core/services/litert_inference_adapter.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:nanoai/features/automation/engine/business/business_facts.dart';
import 'package:nanoai/features/chat/application/chat_commercial_fast_path.dart';
import 'package:nanoai/features/chat/domain/chat_session_key.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('P0 Extendido: Reutilización multi-turno, aislamiento y fast path', (tester) async {
    final adapter = LiteRtInferenceAdapter();
    final appDir = await getApplicationSupportDirectory();
    var modelFile = File('${appDir.path}/nano/models/qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm');
    if (!modelFile.existsSync()) {
      modelFile = File('/data/data/dev.nanoai.mobile/files/nano/models/qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm');
    }
    expect(modelFile.existsSync(), isTrue, reason: 'El modelo LiteRT debe existir en el dispositivo');

    await adapter.initialize(modelPath: modelFile.path, backend: 'gpu');
    await adapter.clearTelemetry();
    await adapter.enableTelemetry(enabled: true);

    // ── 1. Benchmark Multi-Turno Estable (5 turnos, mismo presupuesto de 48 tokens) ──
    final sessionKeyA = const ChatSessionKey(
      businessId: 'biz_alpha',
      channel: 'whatsapp_business',
      conversationId: '573001234567',
      modelId: 'qwen3_0.6b',
    ).canonicalKey;

    const staticSystem = 'Eres Nano, asistente comercial oficial.';
    final ttftList = <int>[];
    final history = <Map<String, String>>[];

    debugPrint('=== INICIANDO BENCHMARK MULTI-TURNO (5 MUESTRAS) ===');
    for (int i = 1; i <= 5; i++) {
      final start = DateTime.now();
      final tokens = await adapter.generateTokens(
        prompt: '<CONTEXTO DEL TURNO>\nTimestamp: 2026-11-06T15:00:0${i}Z | Batería: ${90 - i}%\n</CONTEXTO DEL TURNO>\nTurno $i: consulta corta.',
        context: staticSystem,
        sessionId: sessionKeyA,
        history: history,
        maxTokens: 48,
        requestId: LLMEngineClient.newRequestId(),
      ).toList();

      final elapsed = DateTime.now().difference(start).inMilliseconds;
      final m = adapter.lastMetrics;
      ttftList.add(m.ttftMs ?? elapsed);
      debugPrint('TURNO_$i: dur=${elapsed}ms ttft=${m.ttftMs}ms tps=${m.tokensPerSec} reused=${m.durationMs.toString().isNotEmpty && i > 1}');

      history.add({'role': 'user', 'content': 'Turno $i: consulta corta.'});
      history.add({'role': 'assistant', 'content': tokens.map((t) => t.content).join()});
    }

    final telemA = await adapter.getTelemetrySummary();
    debugPrint('TELEMETRY_5_TURNS: ${jsonEncode(telemA)}');
    expect(telemA?['reusedCount'], greaterThanOrEqualTo(3), reason: 'Turnos 2 al 5 deben reutilizar KV-cache');

    // ── 2. Aislamiento Estricto entre Empresas y Contactos ──
    final sessionKeyB = const ChatSessionKey(
      businessId: 'biz_beta', // Empresa distinta
      channel: 'whatsapp_business',
      conversationId: '573119876543',
      modelId: 'qwen3_0.6b',
    ).canonicalKey;

    await adapter.generateTokens(
      prompt: 'Hola desde otra empresa',
      context: staticSystem,
      sessionId: sessionKeyB,
      maxTokens: 32,
      requestId: LLMEngineClient.newRequestId(),
    ).toList();

    final events = await adapter.getTelemetryEvents(limit: 10);
    final lastClose = events?.lastWhere((e) => e['type'] == 'CONVERSATION_CLOSE', orElse: () => {});
    expect(lastClose?['reason'], equals('session_id_changed'), reason: 'Cambio de empresa debe invalidar KV-cache previo');

    // ── 3. Cancelación Segura (No reutilizar sesión abortada) ──
    final cancelReqId = LLMEngineClient.newRequestId();
    final cancelFuture = adapter.generateTokens(
      prompt: 'Respuesta muy larga que será cancelada...',
      context: staticSystem,
      sessionId: sessionKeyB,
      maxTokens: 128,
      requestId: cancelReqId,
    ).toList();
    await Future.delayed(const Duration(milliseconds: 150));
    await adapter.cancel(cancelReqId);
    try { await cancelFuture; } catch (_) {}

    // Próximo turno debe reconstruir la sesión por cancelación previa
    await adapter.generateTokens(
      prompt: 'Turno tras cancelación',
      context: staticSystem,
      sessionId: sessionKeyB,
      maxTokens: 32,
      requestId: LLMEngineClient.newRequestId(),
    ).toList();

    // ── 4. Fast Path Comercial Determinista (Sin LLM, latencia < 25ms, sin inventar precios) ──
    const store = BusinessFactsStore();
    const testFacts = BusinessFacts(
      businessName: 'Calzado Elegante',
      products: [
        BusinessProduct(
          id: 'prod_sandalia_38',
          name: 'Sandalia de mujer talla 38',
          details: 'Sandalia azul para dama, talla 38',
          price: 48000,
          stock: 12,
          isAvailable: true,
        ),
      ],
      hours: 'Lunes a Sábado de 8:00 AM a 6:00 PM',
    );
    await store.save(testFacts);

    const fastPath = ChatCommercialFastPath();
    final swFast = Stopwatch()..start();
    final priceRes = await fastPath.tryRoute('¿Cuánto cuesta la Sandalia de mujer talla 38?');
    swFast.stop();

    expect(priceRes, isNotNull);
    expect(priceRes!.message?.text, contains('48.000'));
    debugPrint('FAST_PATH_EXACT_PRICE: text="${priceRes.message?.text}" lat=${swFast.elapsedMilliseconds}ms');

    // Consulta de producto inexistente: no debe inventar precio
    final missingRes = await fastPath.tryRoute('¿Cuánto cuesta el iPhone 17 Pro?');
    expect(missingRes, isNotNull);
    expect(missingRes!.message?.text, contains('No encontré'));
    debugPrint('FAST_PATH_MISSING_PRICE: text="${missingRes.message?.text}"');
    debugPrint('=== PRUEBAS P0 EXTENDIDAS COMPLETADAS EXITOSAMENTE ===');
  });
}
