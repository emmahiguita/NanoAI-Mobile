// Puente de inferencia real. Suscribe eventos antes de generar y correlaciona cada turno.
// No oculta errores ni reemplaza métricas desconocidas por cifras estimadas.
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'execution_budget.dart';
import 'package:flutter/services.dart';
import '../performance/nano_device_performance_tier.dart';
import 'desktop_litert_runner.dart';
import 'generative_inference_port.dart';
import 'llm_engine_client.dart';
part 'litert_stream_lifecycle.dart';

final class LiteRtInferenceAdapter implements GenerativeInferencePort {
  static const _channel = MethodChannel('com.nanoai/litert');
  static const _events = EventChannel('com.nanoai/litert_stream');
  final DesktopLiteRtRunner _desktopRunner = DesktopLiteRtRunner();
  String? _path, _requestedPath, _backend, _requestId;
  LiteRtMetrics _metrics = const LiteRtMetrics();
  @override
  String get providerId => 'local_litert_lm';
  @override
  bool get isConfigured => _path != null;
  bool get isInitialized => isConfigured;
  String? get currentModelPath => _path;
  String? get currentBackend => _backend;
  bool get hasActiveRequest => _requestId != null;
  // Propiedad independiente de la selección visible en el catálogo.
  bool ownsRequest(String id) => _requestId == id;
  LiteRtMetrics get lastMetrics => _metrics;

  bool get _isDesktopHost =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  Future<Map<String, dynamic>> checkAvailability() async {
    if (_isDesktopHost) {
      return {'supported': _desktopRunner.findExecutable() != null};
    }
    return await _channel.invokeMapMethod<String, dynamic>('isAvailable') ??
        const {'supported': false};
  }

  // Consulta JNI: el supervisor puede haber liberado el modelo por inactividad.
  Future<bool> isReady() async {
    if (_isDesktopHost) {
      return _path != null && _desktopRunner.canRunModel(_path!);
    }
    final status = await _channel.invokeMapMethod<String, dynamic>('status');
    // Registra solo identidad/estado, nunca el contenido privado de la conversación.
    debugPrint(
      '[LiteRT] loaded=${status?['loaded']} '
      'samePath=${status?['modelPath'] == _path} '
      'sameBackend=${status?['backend'] == _backend}',
    );
    return status?['loaded'] == true &&
        status?['modelPath'] == _path &&
        status?['backend'] == _backend;
  }

  // Solo declara éxito después de que Engine.initialize() haya terminado realmente.
  Future<bool> initialize({
    required String modelPath,
    String backend = 'gpu',
  }) async {
    if (_isDesktopHost) {
      if (!_desktopRunner.canRunModel(modelPath)) return false;
      _requestedPath = modelPath;
      _path = modelPath;
      _backend = backend;
      return true;
    }
    if (_requestedPath == modelPath && _backend == backend && await isReady()) {
      return true;
    }
    _path = null;
    _requestedPath = null;
    _backend = null;
    final response = await _channel.invokeMapMethod<String, dynamic>(
      'initialize',
      {'modelPath': modelPath, 'backend': backend},
    );
    if (response?['success'] != true) return false;
    _requestedPath = modelPath;
    _path = response?['modelPath'] as String?;
    _backend = response?['backend'] as String?;
    return _path != null && _backend != null;
  }

  /// Prueba GPU disponible y recupera con CPU si el delegado rechaza el modelo.
  /// En equipos <= 4.5 GB RAM entra directo a CPU XNNPACK para evitar compilación OpenCL lenta.
  Future<bool> initializeWithFallback({
    required String modelPath,
    required bool prefersGpu,
  }) async {
    if (!prefersGpu || NanoDevicePerformanceTier.instance.isLowRam) {
      return initialize(modelPath: modelPath, backend: 'cpu');
    }
    try {
      if (await initialize(modelPath: modelPath, backend: 'gpu')) return true;
    } catch (error) {
      debugPrint('[LiteRT] GPU no compatible: ${error.runtimeType}');
    }
    await release();
    return initialize(modelPath: modelPath, backend: 'cpu');
  }

  Future<T?> _callAndroid<T>(Future<T?> Function() call) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      return await call();
    } on MissingPluginException {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getHardwareProfile() =>
      _callAndroid(() => _channel.invokeMapMethod<String, dynamic>('getHardwareProfile'));

  Future<Map<String, dynamic>?> getTelemetrySummary() =>
      _callAndroid(() => _channel.invokeMapMethod<String, dynamic>('getTelemetrySummary'));

  Future<List<Map<dynamic, dynamic>>?> getTelemetryEvents({int limit = 50}) =>
      _callAndroid(() => _channel.invokeListMethod<Map<dynamic, dynamic>>('getTelemetryEvents', {'limit': limit}));

  Future<bool> clearTelemetry() async =>
      await _callAndroid(() => _channel.invokeMethod<bool>('clearTelemetry')) ?? false;

  Future<bool> enableTelemetry({bool enabled = true}) async =>
      await _callAndroid(() => _channel.invokeMethod<bool>('enableTelemetry', {'enabled': enabled})) ?? false;

  // La cancelación llega a Conversation.cancelProcess(), no solo al receptor visual.
  Future<bool> cancel(String id) async {
    if (_isDesktopHost) return _desktopRunner.cancel(id);
    return await _channel.invokeMethod<bool>('cancel', {'requestId': id}) ?? false;
  }

  @override
  Future<String?> generate({
    required String prompt,
    double temperature = 0.3,
    int maxTokens = 320,
    String? sessionId,
  }) async {
    final buffer = StringBuffer();
    await for (final token in generateTokens(
      prompt: prompt,
      temperature: temperature,
      maxTokens: maxTokens,
      sessionId: sessionId,
      requestId: LLMEngineClient.newRequestId(),
    )) {
      if (!token.stop) buffer.write(token.content);
    }
    return buffer.toString();
  }

  Stream<String> generateStream({
    required String prompt,
    double temperature = 0.3,
    int maxTokens = 512,
    String? sessionId,
  }) => generateTokens(
    prompt: prompt,
    temperature: temperature,
    maxTokens: maxTokens,
    sessionId: sessionId,
    requestId: LLMEngineClient.newRequestId(),
  ).where((event) => !event.stop).map((event) => event.content);

  Future<bool> release() async {
    if (_requestId != null) await cancel(_requestId!);
    if (_isDesktopHost) {
      await _desktopRunner.cancel(null);
      _path = null;
      _requestedPath = null;
      _backend = null;
      return true;
    }
    final ok = await _channel.invokeMethod<bool>('release') ?? false;
    if (ok) {
      _path = null;
      _requestedPath = null;
      _backend = null;
    }
    return ok;
  }

  Future<LiteRtMetrics> fetchMetrics() async {
    if (kIsWeb || !Platform.isAndroid) return _metrics;
    try {
      final result = await _channel.invokeMapMethod('getMetrics');
      if (result != null) _metrics = LiteRtMetrics.fromMap(result);
    } on MissingPluginException {
      // Sin canal nativo fuera de Android.
    }
    return _metrics;
  }
}
