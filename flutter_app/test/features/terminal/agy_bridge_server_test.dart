import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nanoai/core/services/inference_media_input.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:nanoai/features/terminal/agy_bridge_server.dart';

void main() {
  final bridge = AgyBridgeServer.instance;

  tearDown(() async {
    await bridge.stop();
  });

  test(
    'devuelve únicamente la respuesta generada por el Nano Runtime',
    () async {
      final engine = _FakeEngine(response: 'Respuesta real del motor');
      var readinessChecks = 0;
      expect(
        await bridge.start(
          engine: engine,
          ensureEngineReady: () async {
            readinessChecks++;
            return true;
          },
          modelLabel: 'Modelo local verificado',
        ),
        isTrue,
      );

      final response = await http.post(
        Uri.parse('http://127.0.0.1:${bridge.port}/agy'),
        headers: {'content-type': 'application/json'},
        body: '{"prompt":"hola","format":"text"}',
      );

      expect(response.statusCode, 200);
      expect(response.body, 'Respuesta real del motor');
      expect(engine.lastPrompt, 'hola');
      expect(readinessChecks, 1);
    },
  );

  test('no genera si no puede reactivar el modelo seleccionado', () async {
    final engine = _FakeEngine(response: 'no debe aparecer');
    expect(
      await bridge.start(engine: engine, ensureEngineReady: () async => false),
      isTrue,
    );

    final response = await http.post(
      Uri.parse('http://127.0.0.1:${bridge.port}/agy'),
      headers: {'content-type': 'application/json'},
      body: '{"prompt":"hola","format":"text"}',
    );

    expect(response.statusCode, 503);
    expect(response.body, contains('Motor Nano no disponible'));
    expect(engine.lastPrompt, isNull);
  });

  test(
    'falla de forma explícita cuando el motor no genera respuesta',
    () async {
      final engine = _FakeEngine(throwOnGenerate: true);
      expect(await bridge.start(engine: engine), isTrue);

      final response = await http.post(
        Uri.parse('http://127.0.0.1:${bridge.port}/agy'),
        headers: {'content-type': 'application/json'},
        body: '{"prompt":"hola","format":"json"}',
      );

      expect(response.statusCode, 503);
      expect(response.body, contains('"status":"ERROR"'));
      expect(response.body, contains('Motor Nano no disponible'));
      expect(response.body, isNot(contains('procesado correctamente')));
    },
  );

  test('publica solo el modelo realmente administrado por Nano', () async {
    final engine = _FakeEngine(response: 'ok');
    expect(await bridge.start(engine: engine), isTrue);

    final response = await http.get(
      Uri.parse('http://127.0.0.1:${bridge.port}/agy/models?format=text'),
    );

    expect(response.statusCode, 200);
    expect(response.body, contains('nano-runtime-active'));
    expect(response.body, contains(engine.baseUrl));
    expect(response.body, isNot(contains('gemini-3.8')));
  });
}

class _FakeEngine extends LLMEngineClient {
  _FakeEngine({this.response = '', this.throwOnGenerate = false})
    : super(baseUrl: 'http://nano-runtime.test');

  final String response;
  final bool throwOnGenerate;
  String? lastPrompt;

  @override
  Future<bool> isOnline({
    int attempts = 5,
    Duration requestTimeout = const Duration(seconds: 5),
  }) async => true;

  @override
  Future<LLMResult> generate({
    required String prompt,
    double temperature = 0.7,
    int maxTokens = 256,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    Duration? requestTimeout,
    List<InferenceMediaInput> mediaInputs = const [],
    String? requestId,
    int? queuedAtMs,
  }) async {
    lastPrompt = prompt;
    if (throwOnGenerate) throw StateError('runtime fuera de línea');
    return LLMResult(text: response);
  }
}
