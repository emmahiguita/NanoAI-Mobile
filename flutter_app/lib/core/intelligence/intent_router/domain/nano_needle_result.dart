/// Resultado devuelto por el motor SLM Needle 3 (Cactus Compute).
///
/// Encapsula las llamadas a función estructuradas devueltas por el modelo
/// junto con métricas de rendimiento y confianza para el Safety Gateway.
class NanoNeedleResult {
  const NanoNeedleResult({
    required this.functionCalls,
    required this.confidence,
    required this.latencyMs,
    this.peakRamMb = 18.5,
    this.isOffline = true,
    this.rawOutput,
  });

  /// Lista de llamadas a herramientas estructuradas (ej. `{"name": "...", "arguments": {...}}`).
  final List<Map<String, dynamic>> functionCalls;

  /// Nivel de confianza probabilístico del modelo (0.0 a 1.0).
  final double confidence;

  /// Latencia total del procesamiento en milisegundos.
  final int latencyMs;

  /// Consumo pico de memoria RAM en megabytes.
  final double peakRamMb;

  /// Indica si el procesamiento se completó localmente sin conexión externa.
  final bool isOffline;

  /// Respuesta cruda del motor C/C++ o simulador.
  final String? rawOutput;

  /// `true` cuando el modelo determinó que no corresponde invocar ninguna herramienta.
  bool get isEmpty => functionCalls.isEmpty;

  @override
  String toString() =>
      'NanoNeedleResult(calls: ${functionCalls.length}, confidence: ${confidence.toStringAsFixed(2)}, ${latencyMs}ms, ${peakRamMb}MB)';
}
