// nano_skill_distiller.dart — Motor de evolución y rollback automático de Skills locales.
// QUÉ HACE: Convierte misiones verificadas en Skills locales versionadas y degrada (desactiva)
//           automáticamente cualquier Skill que acumule fallos consecutivos.
// CÓMO FUNCIONA: Normaliza la intención a `triggerPattern`, actualiza latencia promedio (EMA)
//                y registra episodios en [NanoLifecycleStore] para memoria evolutiva.
// POR QUÉ EXISTE: Aplica la fase `Distill` / `Reflect` sin inflar el motor (< 100 líneas).
library;

import 'dart:convert';

import '../lifecycle/nano_lifecycle_state.dart';
import '../lifecycle/nano_lifecycle_store.dart';
import 'nano_distilled_skill.dart';

/// Destila ejecuciones verificadas en habilidades locales reutilizables con auto-rollback.
class NanoSkillDistiller {
  const NanoSkillDistiller(this._store);
  final NanoLifecycleStore _store;

  static const int _rollbackThreshold = 2;

  /// Normaliza una meta libre en un patrón estable de coincidencia local.
  static String normalizePattern(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9áéíóúñ\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Promueve o actualiza una Skill tras una ejecución verificada con éxito.
  Future<NanoDistilledSkill> distillSuccess({
    required String goal,
    required String channel,
    required int latencyMs,
    required String summary,
  }) async {
    final pattern = normalizePattern(goal);
    final now = DateTime.now();
    final existing = await _store.findSkillByPattern(pattern);
    final skill = existing == null
        ? NanoDistilledSkill(
            id: 'sk_${now.millisecondsSinceEpoch}',
            name: goal.length > 42 ? '${goal.substring(0, 42)}…' : goal,
            triggerPattern: pattern,
            channel: channel,
            stepsJson: jsonEncode([{'channel': channel, 'goal': goal}]),
            version: 1,
            successCount: 1,
            failCount: 0,
            consecutiveFails: 0,
            avgLatencyMs: latencyMs,
            enabled: true,
            updatedAt: now,
          )
        : existing.copyWith(
            version: existing.enabled ? existing.version : existing.version + 1,
            successCount: existing.successCount + 1,
            consecutiveFails: 0,
            avgLatencyMs: ((existing.avgLatencyMs * 3) + latencyMs) ~/ 4,
            enabled: true,
            updatedAt: now,
          );
    await _store.upsertSkill(skill);
    await _store.insertEpisode(
      NanoEpisodeRecord(
        id: 'ep_${now.millisecondsSinceEpoch}',
        topic: channel,
        lesson: 'Skill "${skill.name}" verificada en ${latencyMs}ms: $summary',
        outcome: 'success',
        createdAt: now,
      ),
    );
    return skill;
  }

  /// Registra un fallo; si alcanza [_rollbackThreshold], desactiva la Skill automáticamente.
  Future<void> recordFailure(NanoDistilledSkill skill, String reason) async {
    final fails = skill.consecutiveFails + 1;
    final degraded = fails >= _rollbackThreshold;
    final now = DateTime.now();
    await _store.upsertSkill(
      skill.copyWith(
        failCount: skill.failCount + 1,
        consecutiveFails: fails,
        enabled: !degraded,
        updatedAt: now,
      ),
    );
    await _store.insertEpisode(
      NanoEpisodeRecord(
        id: 'ep_${now.millisecondsSinceEpoch}',
        topic: skill.channel,
        lesson: degraded
            ? 'Rollback automático de "${skill.name}" tras $fails fallos: $reason'
            : 'Fallo #$fails en "${skill.name}": $reason',
        outcome: degraded ? 'rollback' : 'failure',
        createdAt: now,
      ),
    );
  }

  /// Destila o degrada la Skill y persiste el [NanoMissionRecord] verificado en un solo flujo.
  Future<NanoMissionRecord> commitOutcome({
    required String idPrefix,
    required String goal,
    required String channel,
    required bool ok,
    required int latencyMs,
    required String summary,
    NanoDistilledSkill? matched,
  }) async {
    final skill = ok
        ? await distillSuccess(goal: goal, channel: channel, latencyMs: latencyMs, summary: summary)
        : matched;
    if (!ok && matched != null) await recordFailure(matched, summary);
    final record = NanoMissionRecord(
      id: '${idPrefix}_${DateTime.now().millisecondsSinceEpoch}',
      goal: goal,
      channel: channel,
      success: ok,
      latencyMs: latencyMs,
      usedSkillId: skill?.id,
      summary: summary,
      createdAt: DateTime.now(),
    );
    await _store.insertMission(record);
    return record;
  }
}
