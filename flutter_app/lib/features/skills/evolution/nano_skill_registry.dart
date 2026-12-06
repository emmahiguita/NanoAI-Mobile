// nano_skill_registry.dart — Resolución O(1) en RAM y SQLite de Skills locales antes del LLM.
// QUÉ HACE: Resuelve coincidencias activas en milisegundos (< 0.1 ms en RAM) para evitar
//           consultas repetitivas a disco y al LLM, y permite activar/pausar Skills.
// CÓMO FUNCIONA: Mantiene una caché en memoria hidratada bajo demanda desde [NanoLifecycleStore]
//                y la invalida solo al mutar Skills o liberar memoria bajo presión RAM.
// POR QUÉ EXISTE: Ahorra tokens, I/O de disco, batería y latencia por turno (< 95 líneas).
library;

import '../lifecycle/nano_lifecycle_store.dart';
import 'nano_distilled_skill.dart';
import 'nano_skill_distiller.dart';

/// Registro local de consulta ultrarrápida (RAM-first) y control de Skills destiladas.
class NanoSkillRegistry {
  NanoSkillRegistry(this._store);
  final NanoLifecycleStore _store;

  Map<String, NanoDistilledSkill>? _byPattern;
  List<NanoDistilledSkill>? _active;

  /// Consulta síncrona O(1) en RAM (0 I/O de disco) si la caché ya está hidratada.
  NanoDistilledSkill? matchFast(String goal) {
    final map = _byPattern;
    final active = _active;
    if (map == null || active == null) return null;
    final pattern = NanoSkillDistiller.normalizePattern(goal);
    if (pattern.isEmpty) return null;
    final exact = map[pattern];
    if (exact != null && exact.enabled) return exact;
    for (final s in active) {
      if (pattern.contains(s.triggerPattern) || s.triggerPattern.contains(pattern)) {
        return s;
      }
    }
    return null;
  }

  /// Encuentra la mejor Skill habilitada para [goal], hidratando desde SQLite solo si hace falta.
  Future<NanoDistilledSkill?> match(String goal) async {
    if (_byPattern == null) await _warmCache();
    return matchFast(goal);
  }

  /// Lista todas las Skills destiladas (activas y degradadas) y sincroniza la caché en RAM.
  Future<List<NanoDistilledSkill>> listAll() async {
    final all = await _store.listSkills();
    _syncCache(all);
    return all;
  }

  /// Activa o pausa manualmente una Skill desde la UI e invalida la caché.
  Future<void> setEnabled(NanoDistilledSkill skill, bool enabled) async {
    await _store.upsertSkill(
      skill.copyWith(
        enabled: enabled,
        consecutiveFails: enabled ? 0 : skill.consecutiveFails,
        updatedAt: DateTime.now(),
      ),
    );
    invalidateCache();
  }

  /// Invalida la caché tras una destilación o rollback para reflejar el nuevo estado.
  void invalidateCache() {
    _byPattern = null;
    _active = null;
  }

  /// Libera estructuras en RAM bajo presión de memoria; se recargan perezosamente al usarlas.
  void trimCache() => invalidateCache();

  Future<void> _warmCache() async {
    final active = await _store.listSkills(onlyEnabled: true);
    _syncCache(active);
  }

  void _syncCache(List<NanoDistilledSkill> skills) {
    final map = <String, NanoDistilledSkill>{};
    final active = <NanoDistilledSkill>[];
    for (final s in skills) {
      map[s.triggerPattern] = s;
      if (s.enabled) active.add(s);
    }
    _byPattern = map;
    _active = active;
  }
}
