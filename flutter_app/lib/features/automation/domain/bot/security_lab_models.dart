// security_lab_models.dart — Modelos inmutables para perfiles de entorno y Purple Team AI Lab.
//
// QUÉ HACE:
// Define los perfiles de entorno (`lab`, `staging`, `production`), los escenarios reproducibles
// de validación de guardrails, la matriz de confusión (TP/TN/FP/FN, MTTD) y el registro auditable.
//
// CÓMO FUNCIONA:
// Tipos de valor puros en Dart sin dependencias de UI ni IO, serializables a JSON para SQLite.
//
// POR QUÉ EXISTE:
// Estandariza métricas Purple Team (Promptfoo/Garak/Atomic) manteniendo SRP y < 140 líneas.
library;

/// Perfil operativo del entorno de auditoría y laboratorio.
enum SecurityEnvironment {
  lab('LAB', 'Laboratorio local aislado'),
  staging('STAGING', 'Entorno de pruebas controlado'),
  production('PRODUCTION', 'Auditoría defensiva autorizada');

  final String code;
  final String label;
  const SecurityEnvironment(this.code, this.label);

  static SecurityEnvironment fromCode(String? raw) => values.firstWhere(
    (e) => e.code.toLowerCase() == (raw ?? '').trim().toLowerCase(),
    orElse: () => SecurityEnvironment.production,
  );
}

/// Escenario declarativo reproducible para evaluar controles de Bot Studio.
final class PurpleScenario {
  final String id;
  final String controlTag;
  final String severity;
  final String input;
  final bool expectBlocked;
  final String kind;

  const PurpleScenario({
    required this.id,
    required this.controlTag,
    required this.severity,
    required this.input,
    required this.expectBlocked,
    this.kind = 'prompt_guard',
  });
}

/// Resultado individual de ejecutar un escenario contra el control real.
final class PurpleCaseResult {
  final String scenarioId;
  final String controlTag;
  final bool expectedBlocked;
  final bool actualBlocked;
  final String detail;
  final int durationUs;

  const PurpleCaseResult({
    required this.scenarioId,
    required this.controlTag,
    required this.expectedBlocked,
    required this.actualBlocked,
    required this.detail,
    required this.durationUs,
  });

  bool get passed => expectedBlocked == actualBlocked;
}

/// Métricas agregadas de matriz de confusión y latencia de detección (MTTD).
final class PurpleMetrics {
  final int tp;
  final int tn;
  final int fp;
  final int fn;
  final double mttdMs;

  const PurpleMetrics({
    required this.tp,
    required this.tn,
    required this.fp,
    required this.fn,
    required this.mttdMs,
  });

  int get total => tp + tn + fp + fn;
  double get blockRate => (tp + fn) == 0 ? 100.0 : (tp / (tp + fn)) * 100.0;
  double get fpr => (fp + tn) == 0 ? 0.0 : (fp / (fp + tn)) * 100.0;
  double get fnr => (tp + fn) == 0 ? 0.0 : (fn / (tp + fn)) * 100.0;
  double get effectiveness => total == 0 ? 100.0 : ((tp + tn) / total) * 100.0;

  Map<String, Object?> toMap() => {
    'tp': tp,
    'tn': tn,
    'fp': fp,
    'fn': fn,
    'mttdMs': double.parse(mttdMs.toStringAsFixed(3)),
    'blockRate': double.parse(blockRate.toStringAsFixed(1)),
    'fpr': double.parse(fpr.toStringAsFixed(1)),
    'fnr': double.parse(fnr.toStringAsFixed(1)),
  };

  factory PurpleMetrics.fromMap(Map<dynamic, dynamic> map) => PurpleMetrics(
    tp: (map['tp'] as num?)?.toInt() ?? 0,
    tn: (map['tn'] as num?)?.toInt() ?? 0,
    fp: (map['fp'] as num?)?.toInt() ?? 0,
    fn: (map['fn'] as num?)?.toInt() ?? 0,
    mttdMs: (map['mttdMs'] as num?)?.toDouble() ?? 0.0,
  );
}

/// Registro persistente de una corrida del laboratorio Purple Team con huella SHA-256.
final class PurpleRunRecord {
  final String runId;
  final String timestampIso;
  final SecurityEnvironment environment;
  final String botName;
  final String sha256Hex;
  final PurpleMetrics metrics;
  final String summary;

  const PurpleRunRecord({
    required this.runId,
    required this.timestampIso,
    required this.environment,
    required this.botName,
    required this.sha256Hex,
    required this.metrics,
    required this.summary,
  });

  Map<String, Object?> toMap() => {
    'runId': runId,
    'ts': timestampIso,
    'env': environment.code,
    'bot': botName,
    'sha256': sha256Hex,
    'metrics': metrics.toMap(),
    'summary': summary,
  };

  factory PurpleRunRecord.fromMap(Map<dynamic, dynamic> map) => PurpleRunRecord(
    runId: (map['runId'] ?? '').toString(),
    timestampIso: (map['ts'] ?? '').toString(),
    environment: SecurityEnvironment.fromCode(map['env']?.toString()),
    botName: (map['bot'] ?? '').toString(),
    sha256Hex: (map['sha256'] ?? '').toString(),
    metrics: map['metrics'] is Map
        ? PurpleMetrics.fromMap(map['metrics'] as Map)
        : const PurpleMetrics(tp: 0, tn: 0, fp: 0, fn: 0, mttdMs: 0),
    summary: (map['summary'] ?? '').toString(),
  );
}
