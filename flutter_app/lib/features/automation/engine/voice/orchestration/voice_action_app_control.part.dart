part of 'voice_action_orchestrator.dart';

/// Control de apertura y cierre de apps con desambiguación vocal (SRP).
///
/// QUÉ HACE: implementa `_runOpenApp` (con desambiguación de apps V32),
/// `_runCloseApp` y la observación del paquete en primer plano.
/// CÓMO FUNCIONA: consulta `VoiceAppLifecycleController`; si hay varias apps
/// coincidentes, guarda un `PendingVoiceConfirmation` con `appCandidates`.
/// POR QUÉ EXISTE: mantiene `voice_action_orchestrator.dart` < 199 líneas (SRP).
extension _VoiceActionAppControl on VoiceActionOrchestrator {
  /// QUÉ HACE: abre una app; si el nombre es ambiguo, pide elegir por voz (V32).
  /// YouTube se abre SIEMPRE dentro de Nano Browser, nunca en la app externa.
  Future<VoiceActionResult> _runOpenApp(
    VoiceActionOperation op,
    String app,
    int startMs,
  ) async {
    final normalized = app.trim().toLowerCase();
    if (normalized.contains('youtube') ||
        await VoiceAppLifecycleController.resolvePackage(app) ==
            'com.google.android.youtube') {
      return _runBrowser(
        op,
        () => NanoYouTubeVoiceBridge.instance.openBrowser(
          url: 'https://m.youtube.com',
        ),
        startMs,
      );
    }
    final pkgs = await VoiceAppLifecycleController.findAppCandidates(app);
    if (pkgs.length > 1) {
      final labels = [for (final p in pkgs) p.split('.').last];
      final prompt = 'Encontré varias apps para "$app": '
          '${[for (var i = 0; i < labels.length; i++) '${i + 1}) ${labels[i]}'].join(', ')}. '
          '¿Cuál elijo?';
      _pending = PendingVoiceConfirmation(
        operation: op,
        prompt: prompt,
        appCandidates: labels,
        appPackages: pkgs,
      );
      return _finalize(
        op,
        VoiceActionState.waitingConfirmation,
        prompt,
        evidence: 'ambiguous_apps=${pkgs.length}',
        data: {'candidates': pkgs},
        startMs: startMs,
      );
    }
    final res = await VoiceAppLifecycleController.openApp(app);
    final ok = res['ok'] == true;
    final pkg = res['packageName']?.toString() ?? '';
    final observedPkg = ok ? await _observeForegroundPackage() : '';
    // V13: solo "verified" si el paquete observado coincide con el pedido.
    // Si Accesibilidad no responde, reportamos `dispatchedUnverified` (honesto).
    final state = !ok
        ? VoiceActionState.failed
        : observedPkg.isEmpty
        ? VoiceActionState.dispatchedUnverified
        : observedPkg == pkg
        ? VoiceActionState.verified
        : VoiceActionState.failed;
    if (state == VoiceActionState.verified) {
      world.setActive(app: pkg.isNotEmpty ? pkg : app);
      world.lastAction = 'open_app:$app';
    }
    final message = switch (state) {
      VoiceActionState.verified => (res['message'] ?? '').toString(),
      VoiceActionState.dispatchedUnverified =>
        '${(res['message'] ?? 'Solicitud de apertura enviada.').toString()} '
            '(Sin Accesibilidad para verificar primer plano.)',
      _ =>
        ok
            ? 'La app no quedó en primer plano (esperado=$pkg, observado=$observedPkg).'
            : (res['message'] ?? 'No pude abrir "$app".').toString(),
    };
    return _finalize(
      op,
      state,
      message,
      evidence: observedPkg.isNotEmpty
          ? 'foreground=$observedPkg'
          : (ok ? 'launch_dispatched_unverified' : 'launch_failed'),
      data: res,
      startMs: startMs,
    );
  }

  /// QUÉ HACE: cierra la app pedida (o la actual) sin matar el proceso de Nano.
  Future<VoiceActionResult> _runCloseApp(VoiceActionOperation op, int startMs) async {
    final res = await VoiceAppLifecycleController.closeApp(rawApp: op.targetApp);
    final ok = res['ok'] == true;
    if (ok) world.lastAction = 'close_app:${op.targetApp ?? 'current'}';
    return _finalize(
      op,
      ok ? VoiceActionState.verified : VoiceActionState.failed,
      (res['message'] ?? '').toString(),
      evidence: 'mode=${res['mode'] ?? 'unknown'}',
      data: res,
      startMs: startMs,
    );
  }

  /// V13: observa el paquete real en primer plano; `''` si Accesibilidad no responde.
  Future<String> _observeForegroundPackage() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
    return snap?['package']?.toString().trim() ?? '';
  }
}
