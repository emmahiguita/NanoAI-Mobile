// nano_lifecycle_engine.dart — Máquina de estados pura y evolutiva de Nano Mobile.
// QUÉ HACE: Orquesta el ciclo `Hibernate -> Summon -> Perceive -> Plan -> Act -> Verify ->
//           Reflect -> Distill -> Hibernate` con retorno garantizado a reposo (`0%` CPU).
// CÓMO FUNCIONA: Consulta `NanoSkillRegistry` antes de planificar, ejecuta la acción real
//                recibida con timeout de `NanoResourceBudget`, verifica resultado y destila
//                aprendizaje en `NanoLifecycleStore` (SQLite).
// POR QUÉ EXISTE: Centraliza la autonomía evolutiva sin procesos zombis (< 170 líneas).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/navigation/nano_owl_living_controller.dart';
import '../evolution/nano_distilled_skill.dart';
import '../evolution/nano_skill_distiller.dart';
import '../evolution/nano_skill_registry.dart';
import 'nano_lifecycle_state.dart';
import 'nano_lifecycle_store.dart';

typedef NanoMissionAction = Future<({bool ok, String summary})> Function(
  NanoDistilledSkill? matchedSkill,
);

/// Proveedor global del motor de ciclo de vida puro de Nano (se libera en `onDispose`).
final nanoLifecycleEngineProvider = ChangeNotifierProvider<NanoLifecycleEngine>((ref) {
  final engine = NanoLifecycleEngine(
    onPhaseChanged: (phase) => ref.read(nanoOwlLivingProvider.notifier).syncAppContext(
      isListening: false,
      isProcessing: phase != NanoLifecyclePhase.hibernate,
      searchExpanded: false,
    ),
  );
  unawaited(engine.hydrate());
  ref.onDispose(engine.dispose);
  return engine;
});

/// Motor determinista de ciclo de vida evolutivo de Nano.
class NanoLifecycleEngine extends ChangeNotifier {
  NanoLifecycleEngine({NanoLifecycleStore? store, void Function(NanoLifecyclePhase)? onPhaseChanged})
      : _store = store ?? NanoLifecycleStore(),
        _onPhaseChanged = onPhaseChanged {
    _distiller = NanoSkillDistiller(_store);
    _registry = NanoSkillRegistry(_store);
  }

  final NanoLifecycleStore _store;
  final void Function(NanoLifecyclePhase)? _onPhaseChanged;
  late final NanoSkillDistiller _distiller;
  late final NanoSkillRegistry _registry;

  NanoLifecyclePhase _phase = NanoLifecyclePhase.hibernate;
  String _statusLine = 'Listo · 0% CPU en reposo';
  List<NanoMissionRecord> _missions = const [];
  List<NanoDistilledSkill> _skills = const [];
  List<NanoEpisodeRecord> _episodes = const [];
  bool _running = false;
  bool _disposed = false;

  NanoLifecyclePhase get phase => _phase;
  String get statusLine => _statusLine;
  NanoResourceBudget get budget => NanoResourceBudget.fromDevice();
  List<NanoMissionRecord> get missions => _missions;
  List<NanoDistilledSkill> get skills => _skills;
  List<NanoEpisodeRecord> get episodes => _episodes;
  bool get isBusy => _running;

  /// Consulta síncrona O(1) en RAM (0 I/O de disco) para baja latencia en Chat.
  NanoDistilledSkill? matchFast(String goal) => _registry.matchFast(goal);

  /// Carga desde SQLite las misiones, episodios y Skills destiladas previas.
  Future<void> hydrate() async {
    try {
      final results = await Future.wait([
        _store.recentMissions(limit: 15), _registry.listAll(), _store.recentEpisodes(limit: 10),
      ]);
      if (_disposed) return;
      _missions = results[0] as List<NanoMissionRecord>;
      _skills = results[1] as List<NanoDistilledSkill>;
      _episodes = results[2] as List<NanoEpisodeRecord>;
      notifyListeners();
    } catch (e) {
      debugPrint('[NanoLifecycle] hydrate omitido: $e');
    }
  }

  /// Ejecuta una misión real atravesando el ciclo puro y regresando siempre a [hibernate].
  Future<NanoMissionRecord?> runMission({
    required String goal, required String channel, required NanoMissionAction action,
  }) async {
    if (_disposed || _running) return null;
    _running = true;
    final sw = Stopwatch()..start();
    final currentBudget = budget;
    NanoDistilledSkill? matchedSkill;
    var ok = false;
    var summary = 'Sin resultado';
    try {
      _setPhase(NanoLifecyclePhase.summon, 'Invocando: $goal');
      _setPhase(NanoLifecyclePhase.perceive, 'Consultando memoria y Skills locales…');
      matchedSkill = await _registry.match(goal);
      _setPhase(
        NanoLifecyclePhase.plan,
        matchedSkill != null
            ? 'Skill verificada v${matchedSkill.version} lista (${matchedSkill.avgLatencyMs} ms)'
            : 'Planificando vía $channel (${currentBudget.tierLabel})',
      );
      for (var attempt = 0; attempt <= currentBudget.maxRetries; attempt++) {
        _setPhase(NanoLifecyclePhase.act, 'Ejecutando ($channel)…');
        final res = await action(matchedSkill).timeout(currentBudget.missionTimeout);
        _setPhase(NanoLifecyclePhase.verify, 'Verificando estado real…');
        ok = res.ok;
        summary = res.summary;
        if (ok) break;
        if (attempt < currentBudget.maxRetries) _setPhase(NanoLifecyclePhase.reflect, 'Reintentando tras fallo: $summary');
      }

      sw.stop();
      if (ok) _setPhase(NanoLifecyclePhase.distill, 'Destilando Skill local…');
      final record = await _distiller.commitOutcome(
        idPrefix: 'ms', goal: goal, channel: channel, ok: ok,
        latencyMs: sw.elapsedMilliseconds, summary: summary, matched: matchedSkill,
      );
      await _syncAfterCommit(record);
      return record;
    } catch (e) {
      sw.stop();
      summary = 'Interrumpido: $e';
      if (matchedSkill != null) {
        await _distiller.recordFailure(matchedSkill, summary);
        _registry.invalidateCache();
      }
      return null;
    } finally {
      _running = false;
      _setPhase(NanoLifecyclePhase.hibernate, ok ? 'Última misión OK · en reposo' : summary);
    }
  }

  /// Registra y destila en segundo plano un turno verificado del Chat (0 ms de bloqueo UI).
  Future<void> recordTurnOutcome({
    required String goal, required String channel, required bool ok,
    required int latencyMs, required String summary,
  }) async {
    if (_disposed) return;
    try {
      final record = await _distiller.commitOutcome(
        idPrefix: 'ch', goal: goal, channel: channel, ok: ok,
        latencyMs: latencyMs, summary: summary, matched: _registry.matchFast(goal),
      );
      await _syncAfterCommit(record);
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('[NanoLifecycle] recordTurnOutcome omitido: $e');
    }
  }

  Future<void> _syncAfterCommit(NanoMissionRecord record) async {
    _registry.invalidateCache();
    if (_disposed) return;
    _missions = [record, ..._missions.take(14)];
    _skills = await _registry.listAll();
  }

  /// Recorta listas y caché SQLite en reposo ante presión de memoria o pausa low-RAM.
  void trimMemory() {
    if (_disposed) return;
    _missions = const [];
    _episodes = const [];
    _registry.trimCache();
    if (!_running) unawaited(_store.close());
    notifyListeners();
  }

  /// Activa o pausa manualmente una Skill desde la interfaz.
  Future<void> toggleSkill(NanoDistilledSkill skill, bool enabled) async {
    await _registry.setEnabled(skill, enabled);
    _skills = await _registry.listAll();
    if (!_disposed) notifyListeners();
  }

  void _setPhase(NanoLifecyclePhase next, String detail) {
    if (_disposed) return;
    _phase = next;
    _statusLine = detail;
    _onPhaseChanged?.call(next);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_store.close());
    super.dispose();
  }
}
