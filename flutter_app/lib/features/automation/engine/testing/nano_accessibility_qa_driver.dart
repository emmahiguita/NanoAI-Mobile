// nano_accessibility_qa_driver.dart — Adaptador real de [NanoQaExtendedDriver] sobre Android Accessibility y Nano Browser.
//
// QUÉ HACE:
// Conecta [NanoQaStepRunner] con `NanoAgentExecutor`, `NanoSnapshot`, `EventDrivenWaiter`,
// `NanoRuntimeApi`, `VoiceAppLifecycleController`, `VoiceAgentUiTools` y `NanoYouTubeVoiceBridge`.
//
// CÓMO FUNCIONA:
// - `tapText` y `tapById` usan [NanoSnapshot] y `tapTargetFor` con `clickTarget`
//   y `StabilityChecker` en lugar de lecturas crudas o `tapOnText` deprecado.
// - `typeText` y `clearText` envían `targetResourceId` y `targetBounds` reales del editor
//   enfocado (obligatorios en `AgentGestureRequests.kt`).
// - `waitForVisible` y `waitForPackage` usan [EventDrivenWaiter] para reaccionar en ms.
//
// POR QUÉ EXISTE:
// Garantiza ejecución QA fluida y contratos exactos con Android (< 190 líneas, DIP/SRP).
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/services/voice/voice_agent_ui_tools.dart';
import '../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import '../../../browser/application/nano_youtube_voice_bridge.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import 'nano_qa_evidence.dart';
import 'nano_qa_ocr_fallback.dart';
import 'nano_qa_popup_guard.dart';
import 'nano_qa_snapshot_matcher.dart';
import 'nano_qa_verified_tap.dart';
import 'nano_qa_step_runner.dart';

final class NanoAccessibilityQaDriver implements NanoQaExtendedDriver {
  NanoAccessibilityQaDriver({
    NanoRuntimeApi? runtime,
    NanoAgentExecutor? executor,
    EventDrivenWaiter? waiter,
  }) : _runtime = runtime ?? NanoRuntimeApi.instance,
       _executor = executor ?? NanoAgentExecutor(api: runtime ?? NanoRuntimeApi.instance),
       _waiter = waiter ?? EventDrivenWaiter();

  final NanoRuntimeApi _runtime;
  final NanoAgentExecutor _executor;
  final EventDrivenWaiter _waiter;

  @override
  Future<bool> openApp(String appOrPackage, {bool? clearTask}) async {
    final shouldClear = clearTask ?? (appOrPackage.trim() != VoiceAppLifecycleController.nanoPackage);
    return (await VoiceAppLifecycleController.openApp(appOrPackage, clearTask: shouldClear))['ok'] == true;
  }

  /// Verifica en tiempo real si `AgentAccessibilityService` está conectado.
  Future<bool> isServiceConnected() async =>
      (await _runtime.agentStatus())?['connected'] == true;

  @override
  Future<bool> openUrl(String url) async =>
      (await NanoYouTubeVoiceBridge.instance.openBrowser(url: url))['ok'] == true;

  @override
  Future<bool> tapText(String text) async {
    final needle = text.trim();
    if (needle.isEmpty) return false;
    return NanoQaOcrFallback.tapTextWithFallback(
      needle: needle,
      tapAccessible: _tapAccessibleText,
      dismissPopup: _dismissPopup,
      runtime: _runtime,
    );
  }

  Future<bool> _tapAccessibleText(String needle) => NanoQaVerifiedTap.tapText(
    needle: needle,
    executor: _executor,
    waiter: _waiter,
    runtime: _runtime,
    dismissPopup: _dismissPopup,
  );

  Future<bool> _dismissPopup() => NanoQaPopupGuard.dismissIfPresent(
    executor: _executor,
    waiter: _waiter,
    runtime: _runtime,
  );

  @override
  Future<bool> tapById(String resourceId) async {
    final snap = await _executor.snapshot();
    if (snap == null || snap.isEmpty) return false;
    final node = NanoQaSnapshotMatcher.findById(snap, resourceId);
    return node != null && await NanoQaSnapshotMatcher.clickNode(_runtime, snap, node);
  }

  @override
  Future<bool> typeText(String text) => NanoQaPopupGuard.writeText(
    executor: _executor,
    waiter: _waiter,
    runtime: _runtime,
    text: text,
  );

  @override
  Future<bool> clearText() => NanoQaPopupGuard.writeText(
    executor: _executor,
    waiter: _waiter,
    runtime: _runtime,
    text: '',
    requireEditor: true,
  );

  @override
  Future<bool> swipe(String direction) async =>
      (await VoiceAgentUiTools.tryExecute('swipe_screen', {'direction': direction}))?['ok'] == true;

  @override
  Future<bool> pressBack() => _runtime.agentGlobalAction('back');

  /// Espera dirigida por eventos sobre accesibilidad; ejecuta OCR solo al agotarse el plazo.
  @override
  Future<bool> waitForVisible(String text, {int timeoutMs = 5000}) async {
    final limit = DateTime.now().add(Duration(milliseconds: timeoutMs.clamp(300, 30000)));
    if (await _isAccessibleVisible(text)) return true;
    while (DateTime.now().isBefore(limit)) {
      final rem = limit.difference(DateTime.now()).inMilliseconds;
      if (rem <= 0) break;
      await _waiter.waitForTransition(timeout: Duration(milliseconds: rem.clamp(100, 600)));
      if (await _isAccessibleVisible(text)) return true;
    }
    if (await _dismissPopup() && await _isAccessibleVisible(text)) return true;
    return NanoQaOcrFallback.isTextVisible(text);
  }

  @override
  Future<bool> isTextVisible(String text) => NanoQaOcrFallback.isVisibleWithFallback(
    text: text,
    checkAccessible: _isAccessibleVisible,
    dismissPopup: _dismissPopup,
  );

  Future<bool> _isAccessibleVisible(String text) async {
    final snap = await _executor.snapshot();
    return snap != null && !snap.isEmpty && NanoQaSnapshotMatcher.containsVisibleText(snap, text);
  }

  @override
  Future<bool> waitForPackage(String packageName, {int timeoutMs = 5000}) =>
      NanoQaEvidence.waitForPackageReady(_executor, _waiter, packageName, timeoutMs: timeoutMs);

  @override
  Future<bool> waitForIdle({int timeoutMs = 1500}) async {
    await _waiter.waitForTransition(
      timeout: Duration(milliseconds: timeoutMs.clamp(150, 5000)),
    );
    return true;
  }

  @override
  Future<bool> isIdVisible(String resourceId) async {
    final snap = await _executor.snapshot();
    return snap != null && NanoQaSnapshotMatcher.findById(snap, resourceId) != null;
  }

  @override
  Future<bool> scrollToText(String text, {String direction = 'up', int maxScrolls = 5}) =>
      NanoQaEvidence.scrollToText(this, _waiter, text, direction: direction, maxScrolls: maxScrolls);

  @override
  Future<bool> submitInput({String expectedPackage = ''}) async =>
      (await _runtime.agentSubmitFocusedInput(expectedPackageName: expectedPackage))?['ok'] == true;

  @override
  Future<bool> tapAt(int x, int y) => _runtime.agentTapAt(x, y);

  @override
  Future<bool> longPressAt(int x, int y, {int durationMs = 600}) =>
      _runtime.agentLongPressAt(x, y, durationMs: durationMs);

  @override
  Future<bool> delay({int timeoutMs = 1000}) async {
    await Future<void>.delayed(Duration(milliseconds: timeoutMs.clamp(50, 30000)));
    return true;
  }

  @override
  Future<({Map<String, dynamic>? snapshot, String? evidencePath})> captureEvidenceSnapshot({
    String prefix = 'qa',
  }) => NanoQaEvidence.captureAtomic(_runtime, prefix: prefix);

  @override
  Future<bool> closeApp(String appOrPackage) async =>
      (await VoiceAppLifecycleController.closeApp(rawApp: appOrPackage))['ok'] == true;

  @override
  Future<Map<String, dynamic>?> takeSnapshot() async {
    final snap = await _runtime.agentDumpSnapshot();
    return snap == null ? null : Map<String, dynamic>.from(snap);
  }
}
