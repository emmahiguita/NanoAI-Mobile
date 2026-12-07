// nano_qa_recorder_bridge.dart — Puente de grabación real de flujos (Record & Replay).
//
// QUÉ HACE:
// Conecta `Estudio QA` con el grabador nativo de `AgentAccessibilityService`
// (`AgentScanRequests.kt` + `FlowScanStepBuffer` + `FlowScanOverlayHud`) para que el
// usuario use cualquier app/APK normalmente y sus acciones reales (taps, long-press,
// texto, contraseñas parametrizadas, scroll y checkpoints) se conviertan en `List<NanoQaStep>`.
//
// CÓMO FUNCIONA:
// - `startRecording(pkg)` lanza la app objetivo con el HUD flotante nativo.
// - `hasCompletedRecording()` detecta sesiones selladas por el HUD (`■ Fin`) y sesiones activas.
// - `consumeRecordedSuite()` traduce cada evento real a `tapById`, `tapText` (priorizado en IDs
//   genéricos de listas), `tapAt`, `longPress`, `typeText` (con `{{clave_N}}` si `requiresInput`),
//   `swipe` o `waitForVisible`.
//
// POR QUÉ EXISTE:
// Permite grabar flujos complejos (búsquedas, formularios, contraseñas seguras y listas) en
// cualquier app sin escribir JSON manualmente (< 165 líneas, SRP).
library;

import 'package:flutter/services.dart';

import '../../../../core/services/nano_runtime_api.dart';
import 'nano_qa_recorder_mapper.dart';
import 'nano_qa_step_runner.dart';

abstract final class NanoQaRecorderBridge {
  static const _floatingChannel = MethodChannel('dev.nanoai/floating');

  /// Verifica si el permiso `SYSTEM_ALERT_WINDOW` del HUD flotante está concedido.
  static Future<bool> hasOverlayPermission() async {
    try {
      return (await _floatingChannel.invokeMethod<bool>('hasPermission')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Abre la pantalla de Ajustes Android para conceder el permiso del HUD flotante.
  static Future<void> openOverlaySettings() async {
    try {
      await _floatingChannel.invokeMethod<void>('requestPermission');
    } on MissingPluginException {
      // Ignorado fuera de Android.
    }
  }

  /// Inicia la grabación interactiva sobre [targetPackage] mostrando el HUD flotante.
  static Future<({bool ok, String message})> startRecording(String targetPackage) async {
    final pkg = targetPackage.trim();
    if (pkg.isEmpty) {
      return (ok: false, message: 'Selecciona una app externa para grabar.');
    }
    try {
      final res = await NanoRuntimeApi.instance.agentStartFlowScan(pkg, showHud: true);
      if (res?['started'] == true) {
        final hudVisible = res?['hudVisible'] == true;
        return (
          ok: true,
          message: hudVisible
              ? 'Grabando en $pkg. Usa la app y toca "■ Fin" en el HUD flotante.'
              : 'Grabando en $pkg (sin burbuja). Al terminar regresa a NanoAI para importar.',
        );
      }
      return (ok: false, message: 'No se pudo iniciar la grabación en $pkg.');
    } catch (e) {
      return (ok: false, message: 'Error al iniciar grabación: $e');
    }
  }

  /// Indica si existe una grabación interactiva activa actualmente en el servicio nativo.
  static Future<bool> isRecording() async {
    final status = await NanoRuntimeApi.instance.agentFlowScanStatus();
    return status?['recording'] == true;
  }

  /// Comprueba si existe una grabación sellada o con pasos listos al volver a NanoAI.
  static Future<bool> hasCompletedRecording() async {
    final status = await NanoRuntimeApi.instance.agentFlowScanStatus();
    if (status == null) return false;
    if (status['hasCompletedSession'] == true) return true;
    final recording = status['recording'] == true;
    final count = (status['stepCount'] as num?)?.toInt() ?? 0;
    return recording && count > 0;
  }

  /// Detiene/consume la grabación activa y la traduce a una suite QA ejecutable.
  static Future<({String suiteName, List<NanoQaStep> steps})?> consumeRecordedSuite() async {
    final raw = await NanoRuntimeApi.instance.agentStopFlowScan();
    if (raw == null) return null;
    final pkg = (raw['targetPackage'] ?? '').toString().trim();
    final rawSteps = raw['steps'];
    if (pkg.isEmpty || rawSteps is! List || rawSteps.isEmpty) return null;

    final steps = <NanoQaStep>[
      NanoQaStep(action: NanoQaAction.openApp, target: pkg, timeoutMs: 8000),
      NanoQaStep(action: NanoQaAction.waitForPackage, target: pkg, timeoutMs: 8000),
    ];

    var secretCount = 0;
    for (final item in rawSteps.whereType<Map>()) {
      if (item['requiresInput'] == true) secretCount++;
      steps.addAll(NanoQaRecorderMapper.mapEvent(item, secretIndex: secretCount));
    }
    steps.add(const NanoQaStep(action: NanoQaAction.snapshot));

    final stamp = DateTime.now();
    final hhmm = '${stamp.hour.toString().padLeft(2, '0')}${stamp.minute.toString().padLeft(2, '0')}';
    return (suiteName: 'Grabado_${pkg.split('.').last}_$hhmm', steps: steps);
  }
}
