// nano_qa_popup_guard.dart — Descarte automático de modales externos (One-Tap, permisos, ANR).
//
// QUÉ HACE:
// Detecta ventanas emergentes de terceros/sistema que interrumpen un flujo QA
// (Google One-Tap en `com.google.android.gms`, `permissioncontroller`, `packageinstaller`)
// y las cierra o acepta de forma segura para que la prueba continúe sin bloquearse.
//
// CÓMO FUNCIONA:
// Inspecciona el [NanoSnapshot] actual. Si pertenece a un paquete de diálogo conocido,
// busca un botón seguro por ID o texto localizado (ES/EN) y ejecuta click; si es un
// modal de login Google One-Tap sin botón accesible, envía acción global `back`.
//
// POR QUÉ EXISTE:
// Basado en el patrón de Fastbot_Android y DroidBot para evitar falsos fallos por
// popups externos no solicitados durante escaneos y suites QA (< 130 líneas, SRP).
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../execution/agent_executor.dart';
import '../execution/event_driven_waiter.dart';
import '../perception/nano_snapshot.dart';
import 'nano_qa_snapshot_matcher.dart';

abstract final class NanoQaPopupGuard {
  static const _gmsPackages = <String>{
    'com.google.android.gms',
  };

  static const _permissionPackages = <String>{
    'com.android.permissioncontroller',
    'com.google.android.permissioncontroller',
    'com.android.packageinstaller',
    'com.google.android.packageinstaller',
  };

  static const _dismissLabels = <String>[
    'ahora no',
    'no, gracias',
    'cancelar',
    'cerrar',
    'omitir',
    'not now',
    'no thanks',
    'cancel',
    'dismiss',
    'skip',
  ];

  static const _allowPermissionLabels = <String>[
    'mientras la app está en uso',
    'solo esta vez',
    'permitir',
    'while using the app',
    'only this time',
    'allow',
  ];

  /// Devuelve `true` si [packageName] corresponde a un modal externo manejable.
  static bool isInterruptingPackage(String packageName) =>
      _gmsPackages.contains(packageName) || _permissionPackages.contains(packageName);

  /// Intenta descartar un modal externo activo. Devuelve `true` si actuó sobre uno.
  static Future<bool> dismissIfPresent({
    required AgentExecutor executor,
    required EventDrivenWaiter waiter,
    required NanoRuntimeApi runtime,
    NanoSnapshot? currentSnap,
  }) async {
    final snap = currentSnap ?? await executor.snapshot();
    if (snap == null || snap.isEmpty) return false;
    final pkg = snap.package;
    if (!isInterruptingPackage(pkg)) return false;

    final handled = _gmsPackages.contains(pkg)
        ? await _dismissGmsModal(snap, runtime)
        : await _handlePermissionDialog(snap, runtime);
    if (!handled) return false;
    await waiter.waitForTransition(timeout: const Duration(milliseconds: 900));
    return true;
  }

  static Future<bool> _dismissGmsModal(NanoSnapshot snap, NanoRuntimeApi runtime) async {
    for (final node in snap.visibleNodes) {
      final id = node.id.toLowerCase();
      if (id.endsWith(':id/cancel') || id.endsWith(':id/close')) {
        if (await _clickNode(snap, node, runtime)) return true;
      }
    }
    if (await _clickMatchingLabel(snap, _dismissLabels, runtime)) return true;
    return runtime.agentGlobalAction('back');
  }

  static Future<bool> _handlePermissionDialog(NanoSnapshot snap, NanoRuntimeApi runtime) async {
    for (final node in snap.visibleNodes) {
      final id = node.id.toLowerCase();
      if (id.contains('permission_allow_foreground') ||
          id.contains('permission_allow_one_time') ||
          id.contains('permission_allow_button')) {
        if (await _clickNode(snap, node, runtime)) return true;
      }
    }
    if (await _clickMatchingLabel(snap, _allowPermissionLabels, runtime)) return true;
    return runtime.agentGlobalAction('back');
  }

  static Future<bool> _clickMatchingLabel(
    NanoSnapshot snap,
    List<String> labels,
    NanoRuntimeApi runtime,
  ) async {
    for (final needle in labels) {
      for (final node in snap.visibleNodes) {
        final txt = '${node.text} ${node.description}'.trim().toLowerCase();
        if (txt.isNotEmpty && txt.contains(needle)) {
          if (await _clickNode(snap, node, runtime)) return true;
        }
      }
    }
    return false;
  }

  static Future<bool> _clickNode(
    NanoSnapshot snap,
    NanoNode node,
    NanoRuntimeApi runtime,
  ) async {
    final target = snap.tapTargetFor(node);
    if (target.bounds.width <= 0 || target.bounds.height <= 0) return false;
    final res = await runtime.agentClickTarget(
      packageName: target.packageName.isNotEmpty ? target.packageName : snap.package,
      resourceId: target.id,
      className: target.type,
      text: target.text,
      description: target.description,
      bounds: [target.bounds.left, target.bounds.top, target.bounds.right, target.bounds.bottom],
    );
    return res?['ok'] == true;
  }

  /// Escribe o limpia texto en el editor enfocado, con reintento de foco en vistas híbridas.
  static Future<bool> writeText({
    required AgentExecutor executor,
    required EventDrivenWaiter waiter,
    required NanoRuntimeApi runtime,
    required String text,
    bool requireEditor = false,
  }) async {
    final snap = await executor.snapshot();
    final editor = snap == null ? null : NanoQaSnapshotMatcher.resolveEditableNode(snap);
    if (editor != null && editor.bounds.width > 0 && editor.bounds.height > 0) {
      return runtime.agentInputTextAtTarget(
        text,
        targetResourceId: editor.id,
        targetBounds: [editor.bounds.left, editor.bounds.top, editor.bounds.right, editor.bounds.bottom],
      );
    }
    if (requireEditor) return false;
    final sent = await runtime.agentInputTextAtTarget(
      text,
      targetResourceId: '',
      targetBounds: const [0, 0, 0, 0],
    );
    if (sent) return true;
    await waiter.waitForTransition(timeout: const Duration(milliseconds: 400));
    return runtime.agentInputTextAtTarget(
      text,
      targetResourceId: '',
      targetBounds: const [0, 0, 0, 0],
    );
  }
}
