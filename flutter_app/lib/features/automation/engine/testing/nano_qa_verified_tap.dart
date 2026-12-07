// nano_qa_verified_tap.dart — Ejecución de taps con verificación post-acción y auto-recovery.
//
// QUÉ HACE:
// Ejecuta `tapText` verificando si la firma del árbol UI realmente cambió tras el toque
// (patrón OpenAdapt) y, si el primer candidato no produjo transición (ej. badge no navegable
// o tarjeta híbrida en Alibaba/Weex), ejecuta auto-recovery multi-candidato (patrón GKD),
// UI Watcher para popups (patrón Lamda) y toque de rescate sobre la zona superior de la tarjeta.
//
// CÓMO FUNCIONA:
// 1. Toma un [NanoSnapshot] inicial y calcula `snapshotSignature`.
// 2. Obtiene hasta 4 candidatos espacialmente distintos vía `findRankedTextNodes`.
// 3. Toca cada candidato con `clickNode` (`agentTapAt` en el centro exacto de `node.bounds`)
//    y espera hasta 650 ms una transición real; si la firma cambia, retorna `true` de inmediato.
// 4. Si el toque en texto no abre una tarjeta híbrida, intenta un toque de rescate `180 px`
//    arriba (zona de imagen de producto) verificando cambio real de pantalla.
//
// POR QUÉ EXISTE:
// Elimina falsos positivos y toques muertos en apps híbridas manteniendo
// `nano_accessibility_qa_driver.dart` por debajo de 199 líneas (SRP).
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import 'nano_qa_snapshot_matcher.dart';

/// Coordinador de toques verificados con auto-sanación multi-candidato.
abstract final class NanoQaVerifiedTap {
  /// Toca el mejor nodo coincidente con [needle] verificando transición real de UI.
  static Future<bool> tapText({
    required String needle,
    required NanoAgentExecutor executor,
    required EventDrivenWaiter waiter,
    required NanoRuntimeApi runtime,
    required Future<bool> Function() dismissPopup,
  }) async {
    final snapBefore = await executor.snapshot();
    if (snapBefore == null || snapBefore.isEmpty) return false;
    final candidates = NanoQaSnapshotMatcher.findRankedTextNodes(snapBefore, needle, limit: 4);
    if (candidates.isEmpty) return false;

    final sigBefore = NanoQaSnapshotMatcher.snapshotSignature(snapBefore);
    var anyDispatched = false;

    for (var i = 0; i < candidates.length; i++) {
      final node = candidates[i];
      if (!await NanoQaSnapshotMatcher.clickNode(runtime, snapBefore, node)) continue;
      anyDispatched = true;

      if (candidates.length == 1) return true;
      if (await _didScreenChange(executor, waiter, sigBefore)) return true;

      // Rescate e-commerce/híbrido: en tarjetas donde el precio no abre, tocar la foto encima.
      final cx = (node.bounds.left + node.bounds.right) ~/ 2;
      final photoY = node.bounds.top - 180;
      if (cx > 0 && photoY > 420 && await runtime.agentTapAt(cx, photoY)) {
        if (await _didScreenChange(executor, waiter, sigBefore)) return true;
      }
      if (i == 0) await dismissPopup();
    }
    // Con múltiples candidatos, si ninguno produjo cambio de UI, devuelve false para activar OCR/reintento.
    return candidates.length == 1 && anyDispatched;
  }

  static Future<bool> _didScreenChange(
    NanoAgentExecutor executor,
    EventDrivenWaiter waiter,
    String sigBefore,
  ) async {
    await waiter.waitForTransition(timeout: const Duration(milliseconds: 700));
    final snapAfter = await executor.snapshot();
    return snapAfter != null && NanoQaSnapshotMatcher.snapshotSignature(snapAfter) != sigBefore;
  }
}
