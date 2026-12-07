// nano_flow_scanner.dart — Explorador acotado multi-pantalla para generar flujos QA.
//
// QUÉ HACE:
// Abre una aplicación Android objetivo, recorre de forma segura sus pantallas
// visibles pulsando controles no destructivos, detecta transiciones reales con
// [EventDrivenWaiter] y construye un [NanoFlowScanResult] con grafo + script QA.
//
// CÓMO FUNCIONA:
// 1. Verifica Accesibilidad y lanza [packageName] esperando `waitForPackage`.
// 2. Identifica cada pantalla con [NanoFlowSignature.fromSnapshot] evitando ciclos.
// 3. Delega registro de pantallas y selección de controles en [NanoFlowScanSession].
// 4. Retrocede (`back`) o relanza si sale de la app y regresa a NanoAI al terminar.
//
// POR QUÉ EXISTE:
// Convierte el escaneo estático de 1 pantalla en un descubridor real de flujos (< 170 líneas).
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import '../perception/nano_snapshot.dart';
import 'nano_accessibility_qa_driver.dart';
import 'nano_flow_graph.dart';
import 'nano_flow_scan_session.dart';
import 'nano_flow_signature.dart';
import 'nano_qa_evidence.dart';
import 'nano_qa_step_runner.dart';

final class NanoFlowScanner {
  NanoFlowScanner({
    NanoRuntimeApi? runtime,
    NanoAgentExecutor? executor,
    EventDrivenWaiter? waiter,
    NanoAccessibilityQaDriver? driver,
  }) : _executor = executor ?? NanoAgentExecutor(api: runtime ?? NanoRuntimeApi.instance),
       _waiter = waiter ?? EventDrivenWaiter(),
       _driver = driver ?? NanoAccessibilityQaDriver(runtime: runtime);

  final NanoAgentExecutor _executor;
  final EventDrivenWaiter _waiter;
  final NanoAccessibilityQaDriver _driver;

  /// Explora [packageName] de forma acotada y genera pasos ejecutables `nano.qa.script.v1`.
  Future<NanoFlowScanResult> scanApp(
    String packageName, {
    int maxScreens = 5,
    int maxActionsPerScreen = 4,
    Duration maxDuration = const Duration(seconds: 30),
    void Function(String status)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final sw = Stopwatch()..start();
    final session = NanoFlowScanSession(packageName);
    final deadline = DateTime.now().add(maxDuration);

    try {
      if (NanoQaEvidence.isLikelyProtectedPackage(packageName)) {
        sw.stop();
        return session.buildResult(
          completed: false,
          summary: 'La app $packageName bloquea Accesibilidad/capturas por política de seguridad.',
          elapsedMs: sw.elapsedMilliseconds,
        );
      }
      onProgress?.call('Verificando Accesibilidad de NanoAI…');
      if (!await _driver.isServiceConnected()) {
        sw.stop();
        return session.buildResult(
          completed: false,
          summary: 'Accesibilidad de NanoAI está inactiva. Actívala para escanear.',
          elapsedMs: sw.elapsedMilliseconds,
        );
      }
      onProgress?.call('Abriendo $packageName…');
      final opened = await _driver.openApp(packageName);
      final arrived = opened && await _driver.waitForPackage(packageName, timeoutMs: 5000);
      debugPrint('[NanoFlowScanner] open=$opened arrived=$arrived pkg=$packageName');
      if (!arrived) {
        sw.stop();
        return session.buildResult(
          completed: false,
          summary: 'No se pudo abrir $packageName o no respondió a tiempo.',
          elapsedMs: sw.elapsedMilliseconds,
        );
      }

      session.steps.add(NanoQaStep(action: NanoQaAction.openApp, target: packageName));
      session.steps.add(NanoQaStep(action: NanoQaAction.waitForPackage, target: packageName));

      var depth = 0;
      NanoSnapshot? carriedSnap;
      while (session.screens.length < maxScreens &&
          DateTime.now().isBefore(deadline) &&
          !(isCancelled?.call() ?? false)) {
        final snap = carriedSnap ??
            await NanoFlowScanSession.readStableSnap(
              _executor,
              _waiter,
              requireControls: session.screens.isEmpty,
            );
        carriedSnap = null;
        if (snap == null || snap.isEmpty) break;
        if (!session.allowedPackages.contains(snap.package)) {
          debugPrint('[NanoFlowScanner] fuera de paquete (${snap.package}); recuperando...');
          if (!await _recover(session, snap.package, deadline)) break;
          continue;
        }

        final sig = NanoFlowSignature.fromSnapshot(snap);
        final currentIndex = session.registerScreen(sig, snap);
        final nextControl = session.pickNextControl(sig, currentIndex, maxActionsPerScreen);
        if (nextControl == null) {
          if (depth <= 0) break;
          await _driver.pressBack();
          await _waiter.waitForTransition(timeout: const Duration(milliseconds: 700));
          depth--;
          continue;
        }

        final label = nextControl.label.isNotEmpty ? nextControl.label : nextControl.key;
        debugPrint('[NanoFlowScanner] s=${session.screens.length} tap="$label" preferId=${nextControl.preferId}');
        onProgress?.call('Pantalla ${session.screens.length}/$maxScreens · probando "$label"…');

        final stepSw = Stopwatch()..start();
        final tapStep = session.buildTapStep(nextControl);
        final tapped = tapStep.action == NanoQaAction.tapById
            ? await _driver.tapById(tapStep.target)
            : await _driver.tapText(tapStep.target);
        debugPrint('[NanoFlowScanner] tapped=$tapped action=${tapStep.action.name}');
        if (!tapped) continue;

        await _waiter.waitForTransition(timeout: const Duration(milliseconds: 1500));
        stepSw.stop();
        if (DateTime.now().isAfter(deadline)) break;

        final afterSnap = await NanoFlowScanSession.readStableSnap(_executor, _waiter);
        if (afterSnap == null || afterSnap.isEmpty) continue;
        if (!session.acceptOrAllowed(afterSnap.package, VoiceAppLifecycleController.nanoPackage)) {
          debugPrint('[NanoFlowScanner] salió a ${afterSnap.package}; recuperando...');
          if (!await _recover(session, afterSnap.package, deadline)) break;
          continue;
        }

        final afterSig = NanoFlowSignature.fromSnapshot(afterSnap);
        if (afterSig != sig) {
          session.recordTransition(
            fromIndex: currentIndex,
            afterSig: afterSig,
            afterSnap: afterSnap,
            tapStep: tapStep,
            elapsedMs: stepSw.elapsedMilliseconds,
          );
          carriedSnap = afterSnap;
          depth++;
        }
      }

      session.steps.add(const NanoQaStep(action: NanoQaAction.snapshot));
      sw.stop();
      final summary =
          'Flujo escaneado: ${session.screens.length} pantallas, '
          '${session.edges.length} transiciones, ${session.steps.length} pasos.';
      debugPrint('[NanoFlowScanner] DONE $summary (${sw.elapsedMilliseconds}ms)');
      return session.buildResult(
        completed: session.screens.isNotEmpty,
        summary: summary,
        elapsedMs: sw.elapsedMilliseconds,
      );
    } finally {
      if (session.screens.isNotEmpty) {
        // Trae NanoAI directo al frente sin enviar Back que pueda cerrar el informe o la Activity.
        final returned = await _driver.openApp(VoiceAppLifecycleController.nanoPackage);
        await _driver.waitForPackage(VoiceAppLifecycleController.nanoPackage, timeoutMs: 2500);
        debugPrint('[NanoFlowScanner] returnToNano=$returned');
      }
    }
  }

  Future<bool> _recover(NanoFlowScanSession s, String pkg, DateTime deadline) =>
      s.recoverPackage(
        driver: _driver,
        executor: _executor,
        waiter: _waiter,
        currentPackage: pkg,
        nanoPackage: VoiceAppLifecycleController.nanoPackage,
        deadline: deadline,
      );
}
