part of 'agent_executor.dart';

/// Escribe en un editor único y espera su foco mediante eventos de Android.
extension _AgentExecutorText on NanoAgentExecutor {
  /// Resuelve el editor y evita una segunda lectura antes del toque de foco.
  Future<AgentExecutionResult> _writeWithSnapshot(
    NanoSelector selector,
    String text,
    NanoSnapshot? snap,
  ) async {
    if (snap == null) {
      return const AgentExecutionResult.failure(
        errorCode: AgentErrorCode.serviceOff,
        reason: 'Accesibilidad apagada o canal sin respuesta.',
      );
    }
    if (snap.isEmpty) {
      return const AgentExecutionResult.failure(
        errorCode: AgentErrorCode.snapshotEmpty,
        reason: 'Snapshot vacío: sin ventana activa (rebind en curso).',
      );
    }

    var resolveSnapshot = snap;
    var resolve = _engine.resolve(selector, resolveSnapshot);
    if (!resolve.isResolved) return _statusFailure(resolve);

    var node = resolve.best!.node;
    if (!node.focused) {
      // Reutiliza la lectura inicial sin omitir la estabilidad del toque.
      final focusTap = await _tapWithSnapshot(selector, resolveSnapshot);
      if (!focusTap.ok) return focusTap;
      final snap2 = await _observeFocusedEditor(
        selector,
        resolveSnapshot.package,
      );
      if (snap2 == null) {
        return AgentExecutionResult.failure(
          errorCode: AgentErrorCode.serviceOff,
          reason: 'Canal murió tras el tap de foco.',
          resolve: resolve,
        );
      }
      if (snap2.package != resolveSnapshot.package) {
        return const AgentExecutionResult.failure(
          errorCode: AgentErrorCode.notActionable,
          reason: 'La aplicación cambió mientras se esperaba el foco.',
        );
      }
      final re = _engine.resolve(selector, snap2);
      if (!re.isResolved) return _statusFailure(re);
      node = re.best!.node;
      if (!node.focused) {
        return AgentExecutionResult.failure(
          errorCode: AgentErrorCode.notActionable,
          reason: 'Campo no enfocable: tras tap de foco sigue sin foco.',
          resolve: re,
        );
      }
      resolve = re;
      resolveSnapshot = snap2;
    }

    final actionability = ActionabilityState.check(
      kind: ActionKind.input,
      node: node,
      unique: true,
      snapshotPackage: resolveSnapshot.package,
      expectedPackage: selector.packageName,
    );
    if (!actionability.actionable) {
      return AgentExecutionResult.failure(
        errorCode: AgentErrorCode.notActionable,
        reason: actionability.failureReason!,
        resolve: resolve,
        actionability: actionability,
      );
    }

    final ok = await _api.agentInputTextAtTarget(
      text,
      targetResourceId: node.id,
      targetBounds: [
        node.bounds.left,
        node.bounds.top,
        node.bounds.right,
        node.bounds.bottom,
      ],
    );
    if (!ok) {
      return AgentExecutionResult.failure(
        errorCode: AgentErrorCode.inputFailed,
        reason: 'La escritura no quedó confirmada por el canal.',
        resolve: resolve,
        actionability: actionability,
      );
    }
    return AgentExecutionResult.ok(
      resolve: resolve,
      actionability: actionability,
      targetNode: node,
    );
  }

  // ── Internos ──────────────────────────────────────────────────────────────

  /// Lee tras el gesto y espera un evento solo si el foco sigue pendiente.
  Future<NanoSnapshot?> _observeFocusedEditor(
    NanoSelector selector,
    String expectedPackage,
  ) async {
    final first = await snapshot();
    if (first == null ||
        first.package != expectedPackage ||
        _engine.resolve(selector, first).best?.node.focused == true) {
      return first;
    }
    await EventDrivenWaiter().waitForEvent(
      expectedPackage: expectedPackage,
      eventTypes: const [
        AccessibilityEventTypes.typeViewFocused,
        AccessibilityEventTypes.typeWindowContentChanged,
      ],
      timeout: const Duration(milliseconds: 250),
    );
    return snapshot();
  }
}
