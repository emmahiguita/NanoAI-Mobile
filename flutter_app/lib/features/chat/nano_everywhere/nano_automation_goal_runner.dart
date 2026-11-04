import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../../core/services/nano_runtime_api.dart';
import '../../../core/services/owl_surface_bridge.dart';
import '../../automation/application/automation_engine.dart';
import '../../automation/domain/automation_goal.dart';
import '../../automation/domain/automation_result.dart';
import '../../automation/domain/prepared_automation_goal.dart';
import '../../automation/engine/governance/action_confirmation.dart';
import '../../automation/engine/planning/whatsapp_component_requests.dart';
import '../../automation/ledger/automation_activity_store.dart';
import 'nano_action_input.dart';

/// QUÉ HACE: Conecta el Búho a la entrada pública de `AutomationEngine` y sincroniza
/// sus pausas de gobernanza con la notificación nativa de confirmación (`0x4E41`).
/// CÓMO FUNCIONA: Al pausarse con un `ActionConfirmation` vigente, invoca
/// `showAutomationConfirmation` y escucha `automationConfirmationActions` para
/// descartar el token si el usuario pulsa «Cancelar» en la barra de Android.
/// POR QUÉ: Garantiza que las acciones iniciadas desde el Búho tengan la misma
/// visibilidad y control de gobernanza en notificaciones que el Dashboard.
final class NanoAutomationGoalRunner {
  NanoAutomationGoalRunner(this.engine, {this.prepare}) {
    _confirmSub = NanoRuntimeApi.instance.automationConfirmationActions.listen((
      action,
    ) {
      if (action == 'cancel' && _pending != null) {
        _pending = null;
        unawaited(NanoRuntimeApi.instance.dismissAutomationConfirmation());
      }
    });
  }

  final AutomationEngine Function() engine;
  final Future<PreparedAutomationGoal> Function(
    String, {
    bool Function()? isCurrent,
  })?
  prepare;
  ({PreparedAutomationGoal prepared, ActionConfirmation token})? _pending;
  ({AutomationEngine engine, String id})? _active;
  StreamSubscription<String>? _confirmSub;

  /// Cancela la ejecución propia, descarta el consentimiento pendiente y cierra la alerta.
  void cancel() {
    if (_pending != null) {
      _pending = null;
      unawaited(NanoRuntimeApi.instance.dismissAutomationConfirmation());
    }
    final active = _active;
    if (active != null) active.engine.cancelExecution(active.id);
    _confirmSub?.cancel();
    _confirmSub = null;
  }

  /// Un objetivo usa un único run. Reanudar conserva executionId y el token
  /// consumible del motor: no existe un «confirmed=true» que eluda su política.
  Future<String> run(String text, String id, bool Function() isCurrent) async {
    if (_active != null) return '[busy] Otra ejecución del búho sigue activa.';
    if (!isCurrent()) return '[cancelled] La tarea ya fue detenida.';
    final confirming = NanoActionInput.isConfirm(text);
    final pending = _pending;
    _pending = null;
    if (confirming) {
      unawaited(NanoRuntimeApi.instance.dismissAutomationConfirmation());
    }
    if (confirming &&
        (pending == null || pending.token.expired || pending.token.consumed)) {
      return '[clarification] No hay una acción pendiente vigente. '
          'Vuelve a escribir la instrucción; no se ejecutó nada.';
    }
    final confirmation = confirming ? pending!.token : null;
    final runId = confirmation?.executionId ?? id;
    final owner = engine();
    _active = (engine: owner, id: runId);
    _record(runId, 'call', 'Objetivo recibido por el coordinador compartido.');
    try {
      await OwlSurfaceBridge.hideForExecution(true);
      final prepared = confirming
          ? pending!.prepared
          : await prepare?.call(text, isCurrent: isCurrent) ??
                PreparedAutomationGoal(AutomationGoal(text: text));
      debugPrint(
        '[owl-goal] prepared: ${prepared.plan == null ? 'dynamic' : 'explicit'}',
      );
      if (!isCurrent()) {
        return '[cancelled] La tarea fue detenida durante su preparación.';
      }
      final goal = prepared.goal;
      var result = await owner.runGoal(
        goal,
        plan: prepared.plan,
        options: AutomationOptions(
          executionId: runId,
          confirmation: confirmation,
          isCurrent: isCurrent,
        ),
      );
      final direct =
          !confirming &&
          (WhatsAppComponentRequests.currentChatDraft(text) != null ||
              WhatsAppComponentRequests.currentReply(text) != null);
      final step = prepared.plan;
      final directToken = result.confirmation;
      if (direct &&
          isCurrent() &&
          result.isPaused &&
          directToken != null &&
          !directToken.expired &&
          !directToken.consumed &&
          step != null &&
          step.length == 1 &&
          step.single.tool == 'whatsapp.send_message' &&
          step.single.args?['replyInPlace'] == true) {
        debugPrint('[owl-goal] resuming direct user action');
        result = await owner.runGoal(
          goal,
          plan: step,
          options: AutomationOptions(
            executionId: runId,
            confirmation: directToken,
            isCurrent: isCurrent,
          ),
        );
      }
      debugPrint('[owl-goal] result: ${result.status.name}');
      _record(runId, result.status.name, result.reason);
      if (!isCurrent()) {
        return '[cancelled] Detención solicitada; revisa cualquier efecto ya iniciado.';
      }
      final token = result.confirmation;
      if (result.isPaused &&
          token != null &&
          !token.expired &&
          !token.consumed) {
        _pending = (prepared: prepared, token: token);
        unawaited(NanoRuntimeApi.instance.showAutomationConfirmation());
        return '[paused] Se requiere tu confirmación.\n'
            'Objetivo: ${goal.text}\nPaso: ${token.stepId}\n'
            'Escribe «Confirmar acción» para autorizar únicamente este paso. '
            'Para descartarlo: «Cancelar acción». ${result.reason}';
      }
      return _describe(result);
    } on FormatException catch (error) {
      debugPrint('[owl-goal] preparation rejected');
      _record(runId, 'clarification', error.message);
      return '[clarification] ${error.message}';
    } catch (_) {
      debugPrint('[owl-goal] result unavailable');
      _record(
        runId,
        'outcomeUnknown',
        'El motor no devolvió un resultado final.',
      );
      return '[outcomeUnknown] La ejecución no devolvió un resultado final. '
          'Comprueba el estado de la app antes de repetir.';
    } finally {
      _active = null;
      await OwlSurfaceBridge.hideForExecution(false);
    }
  }

  String _describe(AutomationResult result) {
    final label = switch (result.status) {
      AutomationResultStatus.completed => 'Objetivo verificado por el motor.',
      AutomationResultStatus.completedUnverified =>
        'La ejecución terminó sin acreditar el objetivo completo.',
      AutomationResultStatus.paused =>
        'La acción está en pausa; no hay un token vigente para autorizarla aquí.',
      AutomationResultStatus.denied => 'La política bloqueó la acción.',
      AutomationResultStatus.noPlan =>
        'No hay un plan ejecutable para esta orden.',
      AutomationResultStatus.failed => 'No se pudo completar el objetivo.',
      AutomationResultStatus.outcomeUnknown =>
        'El resultado es incierto; no repitas la acción sin revisarla.',
      AutomationResultStatus.cancelled => 'Se solicitó detener la tarea.',
    };
    return '[${result.status.name}] $label\n${result.reason}';
  }

  void _record(String id, String state, String detail) {
    AutomationActivityStore.instance.record(
      runId: id,
      route: 'Búho → AutomationEngine → observación/acción/verificación',
      state: state,
      detail: detail,
    );
  }
}
