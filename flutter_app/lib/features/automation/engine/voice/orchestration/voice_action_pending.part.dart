part of 'voice_action_orchestrator.dart';

/// Resolución de confirmaciones y desambiguaciones vocales pendientes (SRP).
///
/// QUÉ HACE: procesa respuestas del usuario como "sí, envía", "cancela" o
/// "el segundo" cuando una operación quedó en estado `waitingConfirmation`.
/// CÓMO FUNCIONA: valida expiración TTL, selecciona candidato por ordinal o
/// nombre y re-invoca `execute` sin permitir re-ejecuciones duplicadas.
/// POR QUÉ EXISTE: mantiene el orquestador y la mensajería por debajo de 190 líneas.
extension _VoiceActionPending on VoiceActionOrchestrator {
  Future<VoiceActionResult?> _resolvePendingUtterance(String utterance) async {
    final active = pendingConfirmation;
    if (active == null) {
      _pending = null;
      return null;
    }
    final lower = utterance.toLowerCase().trim();
    if (RegExp(r'^(?:no|cancela|cancelar|det[eé]n|olv[ií]dalo)\b')
        .hasMatch(lower)) {
      _pending = null;
      return _finalize(
        active.operation,
        VoiceActionState.cancelled,
        'Acción cancelada por el usuario.',
        evidence: 'user_cancelled',
        startMs: DateTime.now().millisecondsSinceEpoch,
      );
    }
    if (active.isAppDisambiguation) {
      final pkg = _pickAppCandidate(
        lower,
        active.appCandidates,
        active.appPackages,
      );
      if (pkg == null) {
        if (NanoVoiceCommandClassifier.isActionCommand(utterance)) {
          _pending = null;
          return null;
        }
        return VoiceActionResult(
          operationId: active.operation.operationId,
          state: VoiceActionState.waitingConfirmation,
          message: active.prompt,
          evidence: 'awaiting_app_selection',
        );
      }
      _pending = null;
      return execute(active.operation.copyWith(targetApp: pkg));
    }
    if (active.isDisambiguation) {
      final picked = _pickCandidate(lower, active.candidates);
      if (picked == null) {
        // Si el usuario dio una nueva orden explícita (ej. "escribe hola", "abre telegram"),
        // descarta la desambiguación anterior en lugar de quedarse bloqueado preguntando.
        if (NanoVoiceCommandClassifier.isActionCommand(utterance)) {
          _pending = null;
          return null;
        }
        return VoiceActionResult(
          operationId: active.operation.operationId,
          state: VoiceActionState.waitingConfirmation,
          message: active.prompt,
          evidence: 'awaiting_candidate_selection',
        );
      }
      final query = (active.operation.recipient ?? '').trim();
      if (query.isNotEmpty) {
        _contacts.registerAlias(query, picked);
      }
      _pending = null;
      return execute(
        active.operation.copyWith(recipient: picked.number),
        resolvedDisplayName: picked.name,
      );
    }
    if (RegExp(r'^(?:s[ií]|confirmo|confirma|env[ií]a|enviar|dale|ok|adelante)\b')
        .hasMatch(lower)) {
      _pending = null;
      return execute(active.operation.copyWith(confirmed: true));
    }
    return null;
  }

  WhatsAppContact? _pickCandidate(
    String lower,
    List<WhatsAppContact> candidates,
  ) {
    const ordinals = [
      ['primero', 'primera', 'uno'],
      ['segundo', 'segunda', 'dos'],
      ['tercero', 'tercera', 'tres'],
      ['cuarto', 'cuarta', 'cuatro'],
      ['quinto', 'quinta', 'cinco'],
    ];
    for (var i = 0; i < ordinals.length && i < candidates.length; i++) {
      final numToken = '${i + 1}';
      if (RegExp('\\b$numToken\\b').hasMatch(lower) ||
          ordinals[i].any((w) => RegExp('\\b$w\\b').hasMatch(lower))) {
        return candidates[i];
      }
    }
    for (final c in candidates) {
      if (lower.contains(c.name.toLowerCase())) return c;
    }
    return null;
  }

  /// QUÉ HACE: elige un paquete de app por ordinal ("el segundo") o por nombre (V32).
  String? _pickAppCandidate(
    String lower,
    List<String> labels,
    List<String> packages,
  ) {
    const ordinals = [
      ['primero', 'primera', 'uno'],
      ['segundo', 'segunda', 'dos'],
      ['tercero', 'tercera', 'tres'],
      ['cuarto', 'cuarta', 'cuatro'],
      ['quinto', 'quinta', 'cinco'],
    ];
    for (var i = 0; i < ordinals.length && i < labels.length; i++) {
      final numToken = '${i + 1}';
      if (RegExp('\\b$numToken\\b').hasMatch(lower) ||
          ordinals[i].any((w) => RegExp('\\b$w\\b').hasMatch(lower))) {
        return packages[i];
      }
    }
    for (var i = 0; i < labels.length; i++) {
      if (lower.contains(labels[i].toLowerCase())) return packages[i];
    }
    return null;
  }

  Future<VoiceActionResult> _runBrowser(
    VoiceActionOperation op,
    Future<Map<String, dynamic>> Function() action,
    int startMs,
  ) async {
    final res = await action();
    final ok = res['ok'] == true;
    if (ok) {
      world.setActive(app: VoiceAppLifecycleController.nanoPackage);
      world.lastAction = op.kind.name;
    }
    return _finalize(
      op,
      ok ? VoiceActionState.verified : VoiceActionState.failed,
      (res['message'] ?? '').toString(),
      evidence: 'player=${res['playerState'] ?? res['url'] ?? 'browser'}',
      data: res,
      startMs: startMs,
    );
  }

  Future<VoiceActionResult> _runDeviceAction(VoiceActionOperation op, int startMs) async {
    final action = (op.query ?? '').trim();
    final ok = await NanoRuntimeApi.instance.agentGlobalAction(action);
    return _finalize(
      op,
      ok ? VoiceActionState.verified : VoiceActionState.failed,
      ok ? 'Acción $action ejecutada.' : 'No pude ejecutar $action.',
      evidence: 'global_action=$action',
      data: {'action': action},
      startMs: startMs,
    );
  }

  Future<VoiceActionResult> _runScreenRead(VoiceActionOperation op, int startMs) async {
    final nodes = await NanoRuntimeApi.instance.agentDumpScreen();
    return _finalize(
      op,
      VoiceActionState.verified,
      'Pantalla leída (${nodes.length} elementos).',
      evidence: 'nodes=${nodes.length}',
      data: {'count': nodes.length, 'nodes': nodes.take(35).toList()},
      startMs: startMs,
    );
  }
}
