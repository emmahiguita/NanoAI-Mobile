part of 'agent_executor.dart';

/// Mantiene la estabilidad y la reidentificación del toque nativo.
extension _AgentExecutorTap on NanoAgentExecutor {
  /// Tap seguro sobre [selector]: snapshot → resolve → contenedor clicable →
  /// actionability → estabilidad → tapAt(centro del bounds).
  Future<AgentExecutionResult> _tapWithSnapshot(
    NanoSelector selector,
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

    final resolve = _engine.resolve(selector, snap);
    if (!resolve.isResolved) return _statusFailure(resolve);

    final best = resolve.best!;
    final target = snap.tapTargetFor(best.node);
    final actionability = ActionabilityState.check(
      kind: ActionKind.tap,
      node: target,
      unique: true,
      snapshotPackage: snap.package,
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

    // Settle + re-resolución: el mismo contenedor debe seguir donde estaba.
    final stableNode = await _waitStableTapTarget(selector, target);
    if (stableNode == null) {
      return AgentExecutionResult.failure(
        errorCode: AgentErrorCode.unstableTarget,
        reason:
            'Objetivo inestable: se movió durante la espera de settle '
            '(${_stability.maxCenterDeltaPx}px / '
            '${_stability.maxSizeChangeRatio * 100}%).',
        resolve: resolve,
        actionability: actionability,
      );
    }

    final native = await _api.agentClickTarget(
      packageName: stableNode.packageName.isNotEmpty
          ? stableNode.packageName
          : snap.package,
      resourceId: stableNode.id,
      className: stableNode.type,
      text: stableNode.text,
      description: stableNode.description,
      bounds: [
        stableNode.bounds.left,
        stableNode.bounds.top,
        stableNode.bounds.right,
        stableNode.bounds.bottom,
      ],
    );
    if (native == null || native['ok'] != true) {
      return AgentExecutionResult.failure(
        errorCode: AgentErrorCode.gestureFailed,
        reason:
            'clickTarget rechazado: ${native?['code'] ?? 'CHANNEL_UNAVAILABLE'}.',
        resolve: resolve,
        actionability: actionability,
      );
    }
    return AgentExecutionResult.ok(
      resolve: resolve,
      actionability: actionability,
      targetNode: stableNode,
    );
  }

  /// Re-resuelve [selector] tras [_stability.wait] y devuelve su contenedor
  /// clicable solo si permanece estable (1 reintento extra).
  Future<NanoNode?> _waitStableTapTarget(
    NanoSelector selector,
    NanoNode originalTarget,
  ) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      await Future<void>.delayed(_stability.wait);
      final snap2 = await snapshot();
      if (snap2 == null || snap2.isEmpty) return null;
      final re = _engine.resolve(selector, snap2);
      final reResolved = re.isResolved
          ? snap2.tapTargetFor(re.best!.node)
          : null;
      if (_stability.isStable(
        original: originalTarget,
        reResolved: reResolved,
      )) {
        return reResolved;
      }
    }
    return null;
  }
}
