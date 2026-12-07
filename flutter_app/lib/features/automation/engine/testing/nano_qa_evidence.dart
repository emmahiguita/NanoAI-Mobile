// nano_qa_evidence.dart — Espera de ventana estable, scroll hacia texto y evidencia PNG atómica.
//
// QUÉ HACE:
// Agrupa operaciones compuestas de QA que requieren múltiples llamadas al agente:
// 1. `waitForPackageReady`: espera transición real y nodos visibles de un paquete.
// 2. `scrollToText`: desliza hasta 5 veces con espera reactiva hasta ver un texto.
// 3. `captureAtomic`: invoca `agentDumpAtomicSnapshot`, guarda el PNG en caché temporal
//    y devuelve mapa + ruta de evidencia (`evidencePath`).
//
// CÓMO FUNCIONA:
// Usa `NanoRuntimeApi.agentDumpAtomicSnapshot(includeScreenshot: true)` evitando
// llamadas separadas que desincronicen el árbol XML de la imagen visual.
//
// POR QUÉ EXISTE:
// Mantiene `nano_accessibility_qa_driver.dart` y `nano_qa_step_runner.dart` bajo `< 200` líneas (SRP).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../../../core/services/nano_runtime_api.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import 'nano_qa_step_runner.dart';

abstract final class NanoQaEvidence {
  /// Espera de forma reactiva hasta que [expectedPackage] muestre nodos visibles en pantalla.
  static Future<bool> waitForPackageReady(
    NanoAgentExecutor executor,
    EventDrivenWaiter waiter,
    String expectedPackage, {
    int timeoutMs = 5000,
  }) async {
    final expected = expectedPackage.trim();
    if (expected.isEmpty) return false;
    final limit = DateTime.now().add(Duration(milliseconds: timeoutMs.clamp(300, 15000)));
    final current = await executor.snapshot();
    if (current != null && current.package == expected && current.visibleNodes.isNotEmpty) {
      return true;
    }
    final firstLeft = limit.difference(DateTime.now()).inMilliseconds;
    if (firstLeft > 0) {
      await waiter.waitForPackage(expected, timeout: Duration(milliseconds: firstLeft));
    }
    while (true) {
      final snap = await executor.snapshot();
      if (snap != null && snap.package == expected && snap.visibleNodes.isNotEmpty) {
        return true;
      }
      final left = limit.difference(DateTime.now()).inMilliseconds;
      if (left <= 0) break;
      await waiter.waitForTransition(timeout: Duration(milliseconds: left.clamp(80, 350)));
    }
    return false;
  }

  /// Desliza hasta [maxScrolls] veces en [direction] (`up` baja por la lista) buscando [text].
  static Future<bool> scrollToText(
    NanoQaDriver driver,
    EventDrivenWaiter waiter,
    String text, {
    String direction = 'up',
    int maxScrolls = 5,
  }) async {
    final target = text.trim();
    if (target.isEmpty) return false;
    if (await driver.isTextVisible(target)) return true;
    final dir = direction.trim().isEmpty ? 'up' : direction.trim();
    final cap = maxScrolls.clamp(1, 8);
    for (var i = 0; i < cap; i++) {
      if (!await driver.swipe(dir)) return false;
      await waiter.waitForTransition(timeout: const Duration(milliseconds: 650));
      if (await driver.isTextVisible(target)) return true;
    }
    return false;
  }

  /// Captura snapshot atómico (nodos + PNG) y persiste la imagen en caché temporal.
  static Future<({Map<String, dynamic>? snapshot, String? evidencePath})> captureAtomic(
    NanoRuntimeApi runtime, {
    String prefix = 'qa',
  }) async {
    final raw = await runtime.agentDumpAtomicSnapshot(includeScreenshot: true);
    if (raw == null) return (snapshot: null, evidencePath: null);
    final cleanMap = Map<String, dynamic>.from(raw);
    final rawBytes = cleanMap.remove('screenshotPng');
    String? evidencePath;
    if (rawBytes is Uint8List && rawBytes.isNotEmpty) {
      evidencePath = await _savePng(rawBytes, prefix: prefix);
    } else if (rawBytes is List<int> && rawBytes.isNotEmpty) {
      evidencePath = await _savePng(Uint8List.fromList(rawBytes), prefix: prefix);
    }
    return (snapshot: cleanMap, evidencePath: evidencePath);
  }

  /// Indica si un paquete suele bloquear Accesibilidad/capturas por política bancaria o de claves.
  static bool isLikelyProtectedPackage(String packageName) {
    final p = packageName.trim().toLowerCase();
    if (p.isEmpty) return false;
    const blocked = {
      'com.google.android.apps.walletnfcrel',
      'com.x8bit.bitwarden',
      'com.onepassword.android',
      'com.dashlane',
      'com.lastpass.lpandroid',
      'com.android.keychain',
      'com.google.android.gms.auth',
      'com.nordpass.android',
      'keepass2android.keepass2android',
    };
    return blocked.contains(p) || p.contains('.bank') || p.contains('.banco') || p.contains('.banca');
  }

  static Future<String?> _savePng(Uint8List bytes, {required String prefix}) async {
    try {
      final root = await getTemporaryDirectory();
      final dir = Directory('${root.path}/nano_qa_evidence');
      if (!await dir.exists()) await dir.create(recursive: true);
      final safe = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final file = File('${dir.path}/${safe}_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
