/// Modelos de datos, respuestas, excepciones y telemetría de estado del motor local llama.cpp.
library;

/// Token individual del stream SSE emitido por `POST /completion`.
class LLMStreamToken {
  final String content;
  final bool stop;
  final double? tps;

  /// Timings del frame final (`ttft_ms`, `prefill_ms`, `decode_tok_s`, etc.).
  final Map<String, dynamic>? timings;

  /// Fase del heartbeat (`model_loading` | `generating`) cuando el frame no trae texto.
  final String? phase;

  const LLMStreamToken({
    required this.content,
    required this.stop,
    this.tps,
    this.timings,
    this.phase,
  });
}

/// Resultado completo de una llamada no-stream a `POST /completion`.
class LLMResult {
  final String text;
  final double? tps;

  /// Timings crudos reportados por el motor (solo métricas numéricas).
  final Map<String, dynamic>? timings;

  const LLMResult({required this.text, this.tps, this.timings});
}

/// Error tipado de comunicación, HTTP o límite de tokens con el motor local.
class LLMEngineException implements Exception {
  final String message;
  LLMEngineException(this.message);

  @override
  String toString() => 'LLMEngineException: $message';
}

/// Estado completo del runtime (`GET /api/status`): telemetría real del OS y viabilidad.
class RuntimeStatus {
  final bool modelLoaded;
  final int modelSizeMb;
  final int contextSize;
  final double faultRate;
  final double? pssMb;
  final double pressureRatio;
  final bool thrashing;
  final int residentWindow;
  final double tokS;

  /// `null` indica sensor térmico no expuesto por el dispositivo.
  final double? temperatureC;
  final ViabilityStatus? viability;

  const RuntimeStatus({
    required this.modelLoaded,
    required this.modelSizeMb,
    required this.contextSize,
    required this.faultRate,
    required this.pssMb,
    required this.pressureRatio,
    required this.thrashing,
    required this.residentWindow,
    required this.tokS,
    required this.temperatureC,
    required this.viability,
  });

  factory RuntimeStatus.fromJson(Map<String, dynamic> j) => RuntimeStatus(
    modelLoaded: j['model_loaded'] as bool? ?? false,
    modelSizeMb: (j['model_size_mb'] as num?)?.toInt() ?? 0,
    contextSize: (j['context_size'] as num?)?.toInt() ?? 0,
    faultRate: (j['fault_rate'] as num?)?.toDouble() ?? 0,
    pssMb: (j['pss_mb'] as num?)?.toDouble(),
    pressureRatio: (j['pressure_ratio'] as num?)?.toDouble() ?? 0,
    thrashing: j['thrashing'] as bool? ?? false,
    residentWindow: (j['resident_window'] as num?)?.toInt() ?? 0,
    tokS: (j['tok_s'] as num?)?.toDouble() ?? 0,
    temperatureC: (j['temperature_c'] as num?)?.toDouble(),
    viability: j['viability'] is Map<String, dynamic>
        ? ViabilityStatus.fromJson(j['viability'] as Map<String, dynamic>)
        : null,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RuntimeStatus &&
          modelLoaded == other.modelLoaded &&
          modelSizeMb == other.modelSizeMb &&
          contextSize == other.contextSize &&
          faultRate == other.faultRate &&
          pssMb == other.pssMb &&
          pressureRatio == other.pressureRatio &&
          thrashing == other.thrashing &&
          residentWindow == other.residentWindow &&
          tokS == other.tokS &&
          temperatureC == other.temperatureC &&
          viability == other.viability;

  @override
  int get hashCode => Object.hash(
    modelLoaded,
    modelSizeMb,
    contextSize,
    faultRate,
    pssMb,
    pressureRatio,
    thrashing,
    residentWindow,
    tokS,
    temperatureC,
    viability,
  );
}

/// Veredicto de viabilidad (`CanRun` vs `ShouldRunInteractive`) devuelto por `/api/viability`.
class ViabilityStatus {
  final String tier;
  final bool canRun;
  final bool shouldRunInteractive;
  final String reason;

  const ViabilityStatus({
    required this.tier,
    required this.canRun,
    required this.shouldRunInteractive,
    required this.reason,
  });

  factory ViabilityStatus.fromJson(Map<String, dynamic> j) => ViabilityStatus(
    tier: j['tier'] as String? ?? 'UNKNOWN',
    canRun: j['can_run'] as bool? ?? false,
    shouldRunInteractive: j['should_run_interactive'] as bool? ?? false,
    reason: j['reason'] as String? ?? '',
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ViabilityStatus &&
          tier == other.tier &&
          canRun == other.canRun &&
          shouldRunInteractive == other.shouldRunInteractive &&
          reason == other.reason;

  @override
  int get hashCode => Object.hash(tier, canRun, shouldRunInteractive, reason);
}
