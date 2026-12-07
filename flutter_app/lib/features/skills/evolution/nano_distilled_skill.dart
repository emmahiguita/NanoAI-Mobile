// nano_distilled_skill.dart — Modelo inmutable de Skill local versionada y evolutiva.
// QUÉ HACE: Representa una habilidad destilada desde misiones verificadas de Nano, con métricas
//           de éxito, fallos consecutivos, latencia promedio y bandera de rollback automático.
// CÓMO FUNCIONA: Serializa hacia/desde SQLite (`distilled_skills`) y expone `successRate`.
// POR QUÉ EXISTE: Permite que Nano evolucione localmente sin depender de la nube (< 100 líneas).
library;

/// Habilidad local destilada por [NanoSkillDistiller] con telemetría de fiabilidad.
class NanoDistilledSkill {
  const NanoDistilledSkill({
    required this.id,
    required this.name,
    required this.triggerPattern,
    required this.channel,
    required this.stepsJson,
    required this.version,
    required this.successCount,
    required this.failCount,
    required this.consecutiveFails,
    required this.avgLatencyMs,
    required this.enabled,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String triggerPattern;
  final String channel;
  final String stepsJson;
  final int version;
  final int successCount;
  final int failCount;
  final int consecutiveFails;
  final int avgLatencyMs;
  final bool enabled;
  final DateTime updatedAt;

  int get totalRuns => successCount + failCount;
  double get successRate => totalRuns == 0 ? 1.0 : successCount / totalRuns;

  NanoDistilledSkill copyWith({
    String? name,
    String? stepsJson,
    int? version,
    int? successCount,
    int? failCount,
    int? consecutiveFails,
    int? avgLatencyMs,
    bool? enabled,
    DateTime? updatedAt,
  }) => NanoDistilledSkill(
    id: id,
    name: name ?? this.name,
    triggerPattern: triggerPattern,
    channel: channel,
    stepsJson: stepsJson ?? this.stepsJson,
    version: version ?? this.version,
    successCount: successCount ?? this.successCount,
    failCount: failCount ?? this.failCount,
    consecutiveFails: consecutiveFails ?? this.consecutiveFails,
    avgLatencyMs: avgLatencyMs ?? this.avgLatencyMs,
    enabled: enabled ?? this.enabled,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'trigger_pattern': triggerPattern,
    'channel': channel,
    'steps_json': stepsJson,
    'version': version,
    'success_count': successCount,
    'fail_count': failCount,
    'consecutive_fails': consecutiveFails,
    'avg_latency_ms': avgLatencyMs,
    'enabled': enabled ? 1 : 0,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  factory NanoDistilledSkill.fromMap(Map<String, Object?> m) => NanoDistilledSkill(
    id: m['id'] as String,
    name: m['name'] as String,
    triggerPattern: m['trigger_pattern'] as String,
    channel: m['channel'] as String,
    stepsJson: m['steps_json'] as String? ?? '[]',
    version: m['version'] as int? ?? 1,
    successCount: m['success_count'] as int? ?? 0,
    failCount: m['fail_count'] as int? ?? 0,
    consecutiveFails: m['consecutive_fails'] as int? ?? 0,
    avgLatencyMs: m['avg_latency_ms'] as int? ?? 0,
    enabled: (m['enabled'] as int? ?? 1) == 1,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int? ?? 0),
  );
}
