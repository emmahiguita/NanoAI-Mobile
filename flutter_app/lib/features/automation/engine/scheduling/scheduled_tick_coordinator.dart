/// Coordinador de ejecucion de reglas temporales basadas en ticks de reloj.
///
/// Principio SOLID: Responsabilidad Unica (SRP).
/// Extrae la logica de evaluacion temporal, prevencion de disparos duplicados
/// por minuto y gestion de ciclo de vida durable (Phase 6 Durable Scheduling).
///
/// Garantias de diseno:
/// - No duplica mensajes salientes: las acciones de tipo `sendMessage` se delegan
///   al AlarmManager nativo de Android para sobrevivir al cierre de Flutter.
/// - Idempotencia por minuto: previene ejecuciones repetidas dentro del mismo lapso.
/// - Reclamo atomico en base de datos (`claimOccurrence`) para evitar colisiones.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../storage/automation_db_store_client.dart';
import 'rule_dispatcher.dart';
import 'rule_engine.dart';
import 'rule_registry.dart';
import 'scheduled_rule.dart';
import 'trigger.dart' show TickEvent;

/// Coordinador de disparos de reglas programadas por tiempo.
class ScheduledTickCoordinator {
  ScheduledTickCoordinator({
    required RuleRegistry registry,
    required RuleEngine engine,
    required RuleDispatcher dispatcher,
  })  : _registry = registry,
        _engine = engine,
        _dispatcher = dispatcher;

  final RuleRegistry _registry;
  final RuleEngine _engine;
  final RuleDispatcher _dispatcher;

  /// Procesa un pulso de reloj y ejecuta las reglas programadas coincidentes.
  Future<List<RuleDispatchResult>> handleTick(TickEvent event) async {
    final matched = _engine.match(_registry.rules, event);
    final hhmm =
        '${event.now.hour.toString().padLeft(2, '0')}:'
        '${event.now.minute.toString().padLeft(2, '0')}';

    debugPrint(
      '[scheduler] time_tick $hhmm cargadas=${_registry.rules.length} '
      'matcheadas=${matched.length}',
    );

    final results = <RuleDispatchResult>[];
    for (final rule in matched) {
      // 1. Los mensajes salientes directos usan AlarmManager nativo.
      if (rule.action == RuleAction.sendMessage) continue;

      // 2. Prevenir disparo duplicado en el mismo minuto.
      if (_hasFiredInCurrentMinute(rule, event.now)) {
        debugPrint(
          '[rules] regla ${rule.id} ya disparada en este minuto ($hhmm); omitida.',
        );
        continue;
      }

      // 3. Orquestacion durable con base de datos local.
      final result = await _executeDurableOccurrence(rule, event.now);
      if (result != null) {
        results.add(result);
      }
    }

    if (results.isNotEmpty) {
      debugPrint(
        '[rules] tick resultados='
        '${results.map((r) => r.outcome.name).join(',')} '
        'razones="${results.map((r) => r.reason).join(' | ')}"',
      );
    }
    return results;
  }

  /// Verifica si la regla ya fue ejecutada en el ano, mes, dia, hora y minuto actual.
  bool _hasFiredInCurrentMinute(ScheduledRule rule, DateTime now) {
    final lf = rule.lastFiredAt;
    if (lf == null) return false;
    return lf.year == now.year &&
        lf.month == now.month &&
        lf.day == now.day &&
        lf.hour == now.hour &&
        lf.minute == now.minute;
  }

  /// Ejecuta la ocurrencia con proteccion durable y reclamo transaccional.
  Future<RuleDispatchResult?> _executeDurableOccurrence(
    ScheduledRule rule,
    DateTime now,
  ) async {
    final scheduledAtMs = (now.millisecondsSinceEpoch ~/ 60000) * 60000;
    final occurrenceId = '${rule.id}@$scheduledAtMs';

    // A. Registrar en estado PENDING.
    await AutomationDbStoreClient.instance.upsertOccurrence(
      rule.id,
      occurrenceId,
      scheduledAtMs,
    );

    // B. Reclamar de forma atomica.
    final claimed = await AutomationDbStoreClient.instance.claimOccurrence(
      occurrenceId,
    );
    if (!claimed) {
      debugPrint('[rules] occurrence $occurrenceId ya fue reclamada; omitida.');
      return null;
    }

    // C. Marcar EXECUTING.
    await AutomationDbStoreClient.instance.updateOccurrenceStatus(
      occurrenceId,
      'EXECUTING',
    );

    // D. Despachar accion programada.
    final r = await _dispatcher.dispatchScheduled(rule);

    // E. Actualizar a estado terminal honesto.
    final succeeded = r.outcome == RuleOutcome.notified ||
        r.outcome == RuleOutcome.drafted;
    final status = succeeded ? 'SUCCEEDED' : 'FAILED';

    await AutomationDbStoreClient.instance.updateOccurrenceStatus(
      occurrenceId,
      status,
      reason: r.reason,
    );

    // F. Actualizar cooldown en el registro si surtio efecto real.
    if (succeeded) {
      _registry.markFired(rule.id, now, outcome: r.outcome.name);
    }

    return r;
  }
}
