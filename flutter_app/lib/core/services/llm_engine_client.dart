import 'dart:async';
import 'package:http/http.dart' as http;
import 'inference_media_input.dart';
import 'llm_engine_health_probe.dart';
import 'llm_engine_models.dart';
import 'llm_engine_stream_runner.dart';
import 'llm_engine_sync_runner.dart';

export 'llm_engine_models.dart';

/// Cliente HTTP hacia el motor `llama.cpp` (`nanortime`) desplegado localmente en loopback.
///
/// Orquesta la configuración del endpoint y delega:
/// - Sondas de salud y viabilidad en [LlmEngineHealthProbe].
/// - Generación síncrona y cancelación en [LlmEngineSyncRunner].
/// - Streaming SSE token-por-token en [LlmEngineStreamRunner].
class LLMEngineClient {
  String baseUrl;
  String? apiKey;
  final Duration timeout;

  Duration get streamIdleTimeout => const Duration(seconds: 45);
  final http.Client _client;
  final http.Client Function()? _streamClientFactory;
  final LlmEngineHealthProbe _healthProbe;
  final LlmEngineSyncRunner _syncRunner;
  final LlmEngineStreamRunner _streamRunner;
  int _activeStreamRequests = 0;

  /// Señal local para que el watchdog no compita con decode/prefill.
  bool get hasActiveStreamRequest => _activeStreamRequests > 0;

  Map<String, String> get _authHeaders => {
    if (apiKey != null && apiKey!.isNotEmpty) 'Authorization': 'Bearer $apiKey',
    if (apiKey != null && apiKey!.isNotEmpty) 'X-Nano-API-Key': apiKey!,
  };

  LLMEngineClient({
    this.baseUrl = 'http://127.0.0.1:8080',
    this.apiKey,
    this.timeout = const Duration(seconds: 240),
    http.Client? client,
    http.Client Function()? streamClientFactory,
    LlmEngineHealthProbe healthProbe = const LlmEngineHealthProbe(),
    LlmEngineSyncRunner syncRunner = const LlmEngineSyncRunner(),
    LlmEngineStreamRunner streamRunner = const LlmEngineStreamRunner(),
  }) : _client = client ?? http.Client(),
       _streamClientFactory = streamClientFactory,
       _healthProbe = healthProbe,
       _syncRunner = syncRunner,
       _streamRunner = streamRunner;

  void updateEndpoint({required String baseUrl, String? apiKey}) {
    this.baseUrl = baseUrl;
    this.apiKey = apiKey;
  }

  /// Genera un `request_id` único para correlacionar `POST /cancel` con el turno activo.
  static String newRequestId() =>
      'req-${DateTime.now().microsecondsSinceEpoch}-${++_requestSeq}';

  static int _requestSeq = 0;

  /// Comprueba `GET /health` con backoff corto durante el arranque del binario.
  Future<bool> isOnline({
    int attempts = 5,
    Duration requestTimeout = const Duration(seconds: 5),
  }) => _healthProbe.isOnline(
    client: _client,
    baseUrl: baseUrl,
    authHeaders: _authHeaders,
    attempts: attempts,
    requestTimeout: requestTimeout,
  );

  /// `GET /api/status` -> `true` si el runtime tiene un GGUF cargado y listo.
  Future<bool> hasModel() => _healthProbe.hasModel(
    client: _client,
    baseUrl: baseUrl,
    authHeaders: _authHeaders,
  );

  /// Espera a que `GET /api/status` confirme la carga en segundo plano del GGUF.
  Future<({bool ready, String? error})> awaitModelReady({
    Duration timeout = const Duration(seconds: 45),
  }) => _healthProbe.awaitModelReady(
    client: _client,
    baseUrl: baseUrl,
    authHeaders: _authHeaders,
    timeout: timeout,
  );

  /// Snapshot completo de telemetría real del OS y viabilidad desde `/api/status`.
  Future<RuntimeStatus> getStatus() => _healthProbe.getStatus(
    client: _client,
    baseUrl: baseUrl,
    authHeaders: _authHeaders,
  );

  /// Veredicto autoritativo del RuntimePlanner en `POST /api/viability`.
  Future<ViabilityStatus> assessModelViability(int modelSizeBytes) =>
      _healthProbe.assessModelViability(
        client: _client,
        baseUrl: baseUrl,
        authHeaders: _authHeaders,
        modelSizeBytes: modelSizeBytes,
      );

  /// Genera una respuesta síncrona contra `POST /completion` (`stream: false`).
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
  }) {
    final effectiveRequestId = (requestId != null && requestId.isNotEmpty)
        ? requestId
        : newRequestId();
    return _syncRunner.generate(
      client: _client,
      baseUrl: baseUrl,
      authHeaders: _authHeaders,
      defaultTimeout: timeout,
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
      effectiveRequestId: effectiveRequestId,
      sessionId: sessionId,
      context: context,
      history: history,
      requestTimeout: requestTimeout,
      queuedAtMs: queuedAtMs,
    );
  }

  /// Genera respuesta streaming SSE contra `POST /completion` (`stream: true`).
  ({Stream<LLMStreamToken> stream, http.Client client, String requestId})
  generateStream({
    required String prompt,
    double temperature = 0.7,
    double topP = 0.9,
    int maxTokens = 256,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
    List<InferenceMediaInput> mediaInputs = const [],
  }) {
    final client = _streamClientFactory?.call() ?? http.Client();
    final controller = StreamController<LLMStreamToken>();
    final effectiveRequestId = (requestId != null && requestId.isNotEmpty)
        ? requestId
        : newRequestId();

    unawaited(
      _streamRunner.run(
        client: client,
        controller: controller,
        baseUrl: baseUrl,
        authHeaders: _authHeaders,
        timeout: timeout,
        prompt: prompt,
        temperature: temperature,
        topP: topP,
        maxTokens: maxTokens,
        sessionId: sessionId,
        context: context,
        history: history,
        requestId: effectiveRequestId,
        onStart: () => _activeStreamRequests++,
        onFinish: () {
          if (_activeStreamRequests > 0) _activeStreamRequests--;
        },
      ),
    );
    return (stream: controller.stream, client: client, requestId: effectiveRequestId);
  }

  /// Cancela de forma cooperativa una generación activa vía `POST /cancel`.
  Future<bool> cancelRequest(String requestId) => _syncRunner.cancelRequest(
    client: _client,
    baseUrl: baseUrl,
    authHeaders: _authHeaders,
    requestId: requestId,
  );

  void dispose() => _client.close();
}
