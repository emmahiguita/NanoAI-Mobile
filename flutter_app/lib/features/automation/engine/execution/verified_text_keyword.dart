import '../perception/nano_selector.dart';
import '../perception/nano_snapshot.dart';
import 'agent_executor.dart';
import 'agent_result.dart';
import 'event_driven_waiter.dart';

typedef TextKeywordResult = ({bool verified, String status, int elapsedUs});
typedef _EditorObservation = ({NanoSnapshot snapshot, NanoNode node});

/// Reemplaza el valor una vez y exige observar exactamente el texto solicitado.
final class VerifiedTextKeyword {
  VerifiedTextKeyword(this._executor);
  final AgentExecutor _executor;
  final _events = EventDrivenWaiter();

  /// La modalidad de diagnóstico con lectura separada cuantifica la duplicación.
  Future<TextKeywordResult> run(
    NanoSelector selector,
    String text, {
    required Duration timeout,
    String? expectedBefore,
    bool reuseSnapshot = true,
  }) async {
    final clock = Stopwatch()..start();
    TextKeywordResult finish(String status) => (
      verified: status == 'verified',
      status: status,
      elapsedUs: clock.elapsedMicroseconds,
    );
    if (!selector.isPackageConstrained ||
        selector.resourceId == null ||
        !selector.resourceId!.startsWith('${selector.packageName}:id/')) {
      return finish('invalidTarget');
    }
    final before = await _observe(
      selector,
      clock,
      timeout,
      exact: expectedBefore,
    );
    if (before == null || clock.elapsed >= timeout) return finish('notReady');
    final executor = _executor;
    final result = reuseSnapshot && executor is SnapshotTextExecutor
        ? await executor.setTextFromSnapshot(selector, text, before.snapshot)
        : await executor.setText(selector, text);
    if (!result.ok && result.errorCode != AgentErrorCode.inputFailed) {
      return finish(result.errorCode?.name ?? 'rejected');
    }
    // Una respuesta incierta se verifica por lectura. La escritura no se repite.
    return finish(
      await _observe(
                selector,
                clock,
                timeout,
                exact: text,
                windowId: before.node.windowId,
              ) !=
              null
          ? 'verified'
          : 'notVerified',
    );
  }

  /// Comprueba el árbol fresco al entrar y después de eventos del paquete.
  Future<_EditorObservation?> _observe(
    NanoSelector selector,
    Stopwatch clock,
    Duration timeout, {
    String? exact,
    int? windowId,
  }) async {
    while (clock.elapsed < timeout) {
      final snap = await _executor.snapshot().timeout(
        timeout - clock.elapsed,
        onTimeout: () => null,
      );
      if (snap == null || snap.package != selector.packageName) return null;
      final candidates = snap.nodes
          .where(
            (node) =>
                node.packageName == selector.packageName &&
                node.id == selector.resourceId &&
                node.editable &&
                node.visible,
          )
          .take(2)
          .toList();
      if (candidates.length > 1) return null;
      if (!snap.truncated && candidates.length == 1) {
        final node = candidates.single;
        if (!node.enabled ||
            node.password ||
            (windowId != null && node.windowId != windowId)) {
          return null;
        }
        if (exact == null || node.text == exact) {
          return (snapshot: snap, node: node);
        }
      }
      final remaining = timeout - clock.elapsed;
      if (remaining <= Duration.zero) break;
      final interval = remaining < const Duration(milliseconds: 150)
          ? remaining
          : const Duration(milliseconds: 150);
      final since = clock.elapsed;
      final event = await _events.waitForEvent(
        expectedPackage: selector.packageName,
        eventTypes: const [
          AccessibilityEventTypes.typeViewTextChanged,
          AccessibilityEventTypes.typeWindowContentChanged,
        ],
        timeout: interval,
      );
      final residual = interval - (clock.elapsed - since);
      if (!event.detected && residual > Duration.zero) {
        await Future<void>.delayed(residual);
      }
    }
    return null;
  }
}
