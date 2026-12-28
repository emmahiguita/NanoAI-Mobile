// nano_qa_auto_wait.dart — Espera inteligente por estabilidad del árbol UI (estilo Maestro).
//
// QUÉ HACE:
// Reemplaza pausas fijas (`sleep`/`delay`) por un bucle reactivo de sondeo sobre
// `driver.takeSnapshot()` que retorna apenas la pantalla se estabiliza (dos capturas
// consecutivas con la misma firma visible) o cuando una condición se cumple.
//
// CÓMO FUNCIONA:
// Calcula una firma ligera determinista (`package|nodeCount|primeras 10 etiquetas`) por cada
// sondeo y detiene la espera en cuanto la firma coincide [stableCycles] veces seguidas,
// respetando [timeoutMs] y el callback opcional [isCancelled].
//
// POR QUÉ EXISTE:
// Reduce flakiness en teléfonos lentos y acelera suites en teléfonos rápidos sin depender
// de tiempos arbitrarios, manteniendo `< 200` líneas (SRP).
library;

import 'nano_qa_driver.dart';
import 'nano_qa_models.dart';

/// Utilidades de espera inteligente (Auto-Wait) para [NanoQaStepRunner].
abstract final class NanoQaAutoWait {
  /// Espera hasta que el árbol UI retornado por [driver.takeSnapshot] se estabilice
  /// durante [stableCycles] lecturas consecutivas, o hasta agotar [timeoutMs].
  static Future<bool> waitUntilSettled(
    NanoQaDriver driver, {
    int timeoutMs = 2500,
    int pollMs = 200,
    int stableCycles = 2,
    bool Function()? isCancelled,
  }) async {
    final limit = timeoutMs.clamp(250, 15000);
    final step = pollMs.clamp(80, 1000);
    final needed = stableCycles.clamp(1, 5);
    final sw = Stopwatch()..start();
    String? prevSig;
    var streak = 0;

    while (sw.elapsedMilliseconds < limit) {
      if (isCancelled?.call() == true) return false;
      final snap = await driver.takeSnapshot();
      if (snap != null) {
        final sig = computeSnapshotFingerprint(snap);
        if (sig.isNotEmpty && sig == prevSig) {
          streak++;
          if (streak >= needed) return true;
        } else {
          prevSig = sig;
          streak = 1;
        }
      }
      final remaining = limit - sw.elapsedMilliseconds;
      if (remaining <= 0) break;
      await Future<void>.delayed(Duration(milliseconds: remaining < step ? remaining : step));
    }
    return prevSig != null && prevSig.isNotEmpty;
  }

  /// Sondea [predicate] periódicamente hasta que devuelva `true`, se cancele o venza [timeoutMs].
  static Future<bool> waitForCondition(
    Future<bool> Function() predicate, {
    int timeoutMs = 5000,
    int pollMs = 220,
    bool Function()? isCancelled,
  }) async {
    final limit = timeoutMs.clamp(200, 30000);
    final step = pollMs.clamp(80, 1000);
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < limit) {
      if (isCancelled?.call() == true) return false;
      if (await predicate()) return true;
      final remaining = limit - sw.elapsedMilliseconds;
      if (remaining <= 0) break;
      await Future<void>.delayed(Duration(milliseconds: remaining < step ? remaining : step));
    }
    return false;
  }

  /// Ejecuta `waitForIdle`: usa driver nativo si está disponible o Auto-Wait por estabilidad de snapshot.
  static Future<(bool, String)> waitForIdleSmart(
    NanoQaDriver driver,
    NanoQaExtendedDriver? ext,
    NanoQaStep step, {
    bool Function()? isCancelled,
  }) async {
    if (ext != null && step.target.trim().toLowerCase() != 'settle') {
      final ok = await ext.waitForIdle(timeoutMs: step.timeoutMs);
      return (ok, 'waitForIdle(${step.timeoutMs}ms)');
    }
    final settled = await waitUntilSettled(
      driver,
      timeoutMs: step.timeoutMs,
      isCancelled: isCancelled,
    );
    return (settled, 'waitForIdle(auto-settle ${step.timeoutMs}ms)');
  }

  /// Calcula una firma compacta y determinista de un snapshot crudo (`Map<String, dynamic>`).
  static String computeSnapshotFingerprint(Map<String, dynamic> snapshot) {
    final pkg = (snapshot['package'] ?? snapshot['packageName'] ?? '').toString().trim();
    final rawNodes = snapshot['nodes'];
    if (rawNodes is! List) return pkg;
    final buf = StringBuffer(pkg)..write('|')..write(rawNodes.length);
    var taken = 0;
    for (final raw in rawNodes.whereType<Map>()) {
      final text = (raw['text'] ?? '').toString().trim();
      final desc = (raw['desc'] ?? raw['description'] ?? '').toString().trim();
      final label = text.isNotEmpty ? text : desc;
      if (label.isEmpty) continue;
      buf..write('|')..write(label.length > 24 ? label.substring(0, 24) : label);
      if (++taken >= 10) break;
    }
    return buf.toString();
  }
}
