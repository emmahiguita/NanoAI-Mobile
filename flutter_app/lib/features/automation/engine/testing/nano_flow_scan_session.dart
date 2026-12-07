// nano_flow_scan_session.dart — Estado y registro de transiciones para [NanoFlowScanner].
//
// QUÉ HACE:
// Mantiene las pantallas descubiertas, aristas verificadas, pasos acumulados y
// controles ya probados por firma estructural durante un escaneo de flujo.
//
// CÓMO FUNCIONA:
// Indexa cada pantalla por su firma [NanoFlowSignature.fromSnapshot], selecciona el
// siguiente control no destructivo pendiente y construye los [NanoQaStep] asociados.
//
// POR QUÉ EXISTE:
// Separa el estado del grafo y la construcción de pasos del bucle de navegación
// en [NanoFlowScanner] para respetar SRP y el límite `< 200` líneas.
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import '../perception/nano_snapshot.dart';
import 'nano_accessibility_qa_driver.dart';
import 'nano_flow_graph.dart';
import 'nano_flow_signature.dart';
import 'nano_qa_popup_guard.dart';
import 'nano_qa_step_runner.dart';

final class NanoFlowScanSession {
  NanoFlowScanSession(this.targetPackage) : allowedPackages = {targetPackage};

  final String targetPackage;
  final Set<String> allowedPackages;
  final List<NanoFlowScreenNode> screens = [];
  final List<NanoFlowTransitionEdge> edges = [];
  final List<NanoQaStep> steps = [];
  final Map<String, int> _indexBySig = {};
  final Map<String, Set<String>> _triedBySig = {};

  /// Registra una pantalla nueva o devuelve el índice existente para [sig].
  int registerScreen(String sig, NanoSnapshot snap) {
    final existing = _indexBySig[sig];
    if (existing != null) return existing;
    final idx = screens.length;
    _indexBySig[sig] = idx;
    screens.add(
      NanoFlowScreenNode(
        index: idx,
        signature: sig,
        packageName: snap.package,
        anchorText: NanoFlowSignature.anchorText(snap),
        controls: NanoFlowSignature.safeControls(snap),
      ),
    );
    return idx;
  }

  /// Selecciona el siguiente control clicable seguro no probado en [sig].
  NanoFlowControl? pickNextControl(
    String sig,
    int screenIndex,
    int maxActionsPerScreen,
  ) {
    final tried = _triedBySig.putIfAbsent(sig, () => <String>{});
    if (tried.length >= maxActionsPerScreen) return null;
    for (final c in screens[screenIndex].controls) {
      if (!c.editable && !tried.contains(c.key)) {
        tried.add(c.key);
        return c;
      }
    }
    return null;
  }

  /// Registra la transición observada entre dos pantallas y añade pasos ejecutables.
  void recordTransition({
    required int fromIndex,
    required String afterSig,
    required NanoSnapshot afterSnap,
    required NanoQaStep tapStep,
    required int elapsedMs,
  }) {
    final toIndex = registerScreen(afterSig, afterSnap);
    edges.add(
      NanoFlowTransitionEdge(
        fromIndex: fromIndex,
        toIndex: toIndex,
        action: tapStep.action,
        target: tapStep.target,
        elapsedMs: elapsedMs,
      ),
    );
    if (edges.length == 1 && screens.isNotEmpty && screens.first.anchorText.isNotEmpty) {
      steps.add(
        NanoQaStep(
          action: NanoQaAction.waitForVisible,
          target: screens.first.anchorText,
          timeoutMs: 6000,
        ),
      );
    }
    final tapKey = '${tapStep.action.name}:${tapStep.target}';
    final prevTap = steps.reversed.where(
      (s) => s.action == NanoQaAction.tapText || s.action == NanoQaAction.tapById,
    );
    if (prevTap.isNotEmpty && '${prevTap.first.action.name}:${prevTap.first.target}' == tapKey) {
      return;
    }
    steps.add(tapStep);
    final anchor = screens[toIndex].anchorText;
    if (anchor.isNotEmpty) {
      steps.add(NanoQaStep(action: NanoQaAction.waitForVisible, target: anchor));
    }
    steps.add(const NanoQaStep(action: NanoQaAction.waitForIdle, timeoutMs: 900));
  }

  /// Registra el paquete compañero si no es ajeno/sistema (ej. `com.oplus.wirelesssettings`).
  bool acceptOrAllowed(String pkg, String nanoPkg) {
    if (allowedPackages.contains(pkg)) return true;
    if (NanoFlowSignature.isDisallowedForeignPackage(pkg, nanoPkg)) return false;
    allowedPackages.add(pkg);
    return true;
  }

  /// Construye el paso QA ejecutable óptimo para [control].
  NanoQaStep buildTapStep(NanoFlowControl control) =>
      control.preferId && control.id.isNotEmpty
          ? NanoQaStep(action: NanoQaAction.tapById, target: control.id)
          : NanoQaStep(action: NanoQaAction.tapText, target: control.label);

  /// Empaqueta el resultado final del escaneo con latencia medida.
  NanoFlowScanResult buildResult({
    required bool completed,
    required String summary,
    required int elapsedMs,
  }) => NanoFlowScanResult(
    targetPackage: targetPackage,
    completed: completed,
    summary: summary,
    screens: screens,
    edges: edges,
    steps: steps,
    elapsedMs: elapsedMs,
  );

  /// Lee el snapshot esperando settle si la ventana está vacía, en `systemui` o en splash inicial.
  static Future<NanoSnapshot?> readStableSnap(
    NanoAgentExecutor executor,
    EventDrivenWaiter waiter, {
    bool requireControls = false,
  }) async {
    var snap = await executor.snapshot();
    for (var attempt = 0; attempt < 3; attempt++) {
      final empty = snap == null || snap.isEmpty || snap.package == 'com.android.systemui';
      final splashWithoutControls = requireControls &&
          snap != null &&
          NanoFlowSignature.safeControls(snap).isEmpty;
      if (!empty && !splashWithoutControls) break;
      await waiter.waitForTransition(
        timeout: Duration(milliseconds: splashWithoutControls ? 900 : 450),
      );
      snap = await executor.snapshot();
    }
    return snap;
  }

  /// Recupera la app objetivo si la navegación salió hacia un paquete externo o del sistema.
  Future<bool> recoverPackage({
    required NanoAccessibilityQaDriver driver,
    required NanoAgentExecutor executor,
    required EventDrivenWaiter waiter,
    required String currentPackage,
    required String nanoPackage,
    required DateTime deadline,
  }) async {
    final isNano = currentPackage == nanoPackage;
    if (NanoQaPopupGuard.isInterruptingPackage(currentPackage)) {
      await NanoQaPopupGuard.dismissIfPresent(
        executor: executor,
        waiter: waiter,
        runtime: NanoRuntimeApi.instance,
      );
      final snap = await executor.snapshot();
      if (snap != null && allowedPackages.contains(snap.package)) return true;
    }
    if (!isNano && !currentPackage.contains('launcher') && currentPackage.isNotEmpty) {
      await driver.pressBack();
      await waiter.waitForTransition(timeout: const Duration(milliseconds: 750));
      final snap = await executor.snapshot();
      if (snap != null && allowedPackages.contains(snap.package)) return true;
    }
    if (DateTime.now().isAfter(deadline)) return false;
    await driver.openApp(targetPackage);
    return driver.waitForPackage(targetPackage, timeoutMs: 3000);
  }
}
