part of 'voice_action_orchestrator.dart';

/// Búsqueda de agenda, resolución del canal activo y entrega UI/Intent de mensajería.
///
/// QUÉ HACE: implementa `_runFindContact`, detecta qué app de mensajería está en
/// pantalla (`_resolveTargetMessagingPackage`) y entrega el chat o mensaje en
/// WhatsApp y Telegram (`_tryDirectUiChat`, `_deliverResolvedChat`).
/// CÓMO FUNCIONA: en Telegram prioriza siempre la navegación UI verificada (evitando
/// enlaces `tg://msg` frágiles) y en WhatsApp usa UI cuando ya está abierta o Intent.
/// POR QUÉ EXISTE: mantiene `voice_action_messaging.part.dart` < 185 líneas (SRP).
extension _VoiceActionMessagingDelivery on VoiceActionOrchestrator {
  /// QUÉ HACE: decide el paquete destino respetando el canal explícito o la app visible.
  /// POR QUÉ: si estás dentro de Telegram y dices `"entra al chat de Juan"`, opera en Telegram.
  Future<String> _resolveTargetMessagingPackage(String? explicitApp) async {
    if ((explicitApp ?? '').trim().isNotEmpty) {
      return VoiceMessagingAppHelper.packageFromRawApp(explicitApp);
    }
    final livePkg = await VoiceWhatsAppUiFallback.foregroundPackage();
    if (livePkg != null && VoiceMessagingAppHelper.supportsUiChatNavigation(livePkg)) {
      return livePkg;
    }
    return VoiceMessagingAppHelper.packageFromRawApp(world.activeApp);
  }

  /// QUÉ HACE: intenta entrar directo al chat visible o buscado dentro de la UI actual.
  Future<VoiceActionResult?> _tryDirectUiChat(
    VoiceActionOperation op,
    String targetPkg,
    String query,
    String text,
    int startMs, {
    required bool requireUnique,
  }) async {
    final res = await VoiceWhatsAppUiFallback.openChatInUi(
      packageName: targetPkg,
      query: query,
      text: text,
      requireUnique: requireUnique,
    );
    if (!res.ok) return null;
    _pending = null;
    final matched = res.matchedLabel ?? query;
    world.setActive(app: targetPkg, person: matched, conversation: matched);
    world.lastAction = '${op.kind.name}:$matched';
    return _finalize(
      op,
      VoiceActionState.verified,
      res.message,
      evidence: 'ui_direct_match=$matched',
      data: {'recipient': matched, 'packageName': targetPkg},
      startMs: startMs,
    );
  }

  /// QUÉ HACE: abre el chat resuelto y redacta/envía por UI verificada o Intent nativo.
  Future<VoiceActionResult> _deliverResolvedChat({
    required VoiceActionOperation op,
    required String targetPkg,
    required String appLabel,
    required String contactNumber,
    required String displayName,
    required String rawQuery,
    required String text,
    required int startMs,
  }) async {
    final autoSend = op.kind == VoiceActionKind.sendMessage && op.confirmed;
    if (autoSend) {
      _executedNonIdempotentIds.add(op.operationId);
      // V30: acotar el set en sesiones largas (evict FIFO a 50 entradas).
      if (_executedNonIdempotentIds.length > 50) {
        _executedNonIdempotentIds.remove(_executedNonIdempotentIds.first);
      }
    }

    final isTelegram = VoiceMessagingAppHelper.isTelegramPackage(targetPkg);
    final tryUiFirst = isTelegram ||
        (VoiceMessagingAppHelper.isWhatsAppPackage(targetPkg) &&
            await VoiceWhatsAppUiFallback.isPackageInForeground(targetPkg));

    if (tryUiFirst) {
      var inApp = await VoiceWhatsAppUiFallback.openChatInUi(
        packageName: targetPkg,
        query: displayName,
        text: text,
      );
      if (!inApp.ok && isTelegram && rawQuery.toLowerCase() != displayName.toLowerCase()) {
        inApp = await VoiceWhatsAppUiFallback.openChatInUi(
          packageName: targetPkg,
          query: rawQuery,
          text: text,
        );
      }
      if (inApp.ok) {
        final sent = autoSend && await VoiceWhatsAppUiFallback.sendInActiveChat();
        final matched = inApp.matchedLabel ?? displayName;
        world.setActive(app: targetPkg, person: matched, conversation: matched);
        world.lastAction = '${op.kind.name}:$matched';
        final sendFailed = autoSend && !sent;
        return _finalize(
          op,
          sendFailed ? VoiceActionState.failed : VoiceActionState.verified,
          sendFailed
              ? 'Abrí el chat de $matched en $appLabel, pero no pude confirmar el envío.'
              : (sent ? 'Acción de envío disparada para "$text" a $matched en $appLabel.' : inApp.message),
          evidence: 'in_app_ui=${autoSend ? (sent ? 'send_dispatched' : 'send_failed') : 'draft'}:$matched',
          data: {
            'recipient': matched,
            'number': contactNumber,
            'packageName': targetPkg,
            'deliveryState': autoSend ? (sent ? 'send_dispatched' : 'send_failed') : 'draft_only',
          },
          startMs: startMs,
        );
      }
      // En Telegram, `tg://msg` abre "Reenviar a..." en vez del chat: nunca hacer fallback engañoso.
      if (isTelegram) {
        return _finalize(
          op,
          VoiceActionState.failed,
          inApp.message.isNotEmpty
              ? inApp.message
              : 'No pude abrir el chat verificado de "$displayName" en Telegram.',
          evidence: 'telegram_ui_unverified',
          startMs: startMs,
        );
      }
    }

    final ok = await _share.openChat(
      contact: contactNumber,
      text: text,
      packageName: targetPkg,
      autoSend: autoSend,
    );
    if (!ok) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'No pude abrir el chat de $appLabel con $displayName.',
        evidence: 'open_chat_failed',
        startMs: startMs,
      );
    }

    final observedPkg = await _observeForegroundPackage();
    final canVerifyUi = observedPkg.isNotEmpty;
    final mismatch = canVerifyUi
        ? await VoiceUiScreenHelper.findMismatchedChatHeader([displayName, rawQuery])
        : null;
    if (mismatch != null) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'Se abrió "$mismatch" en lugar de "$displayName". No confirmé el chat.',
        evidence: 'header_mismatch=$mismatch;expected=$displayName',
        startMs: startMs,
      );
    }
    world.setActive(app: targetPkg, person: displayName, conversation: displayName);
    world.remember(
      displayName,
      ResolvedReference(
        entity: contactNumber,
        source: ReferenceSource.explicit,
        confidence: 1.0,
        timestamp: DateTime.now(),
        evidence: 'contacts_contract:$targetPkg',
      ),
    );
    world.lastAction = '${op.kind.name}:$displayName';

    final unverifiedNote = canVerifyUi
        ? ''
        : ' (Activa Accesibilidad para verificar el chat abierto.)';
    final msg = autoSend
        ? 'Envío iniciado a $displayName en $appLabel. Verifica en pantalla que haya salido.$unverifiedNote'
        : text.isNotEmpty
        ? 'Borrador preparado para $displayName en $appLabel.$unverifiedNote'
        : 'Chat de $appLabel abierto con $displayName.$unverifiedNote';
    return _finalize(
      op,
      canVerifyUi ? VoiceActionState.verified : VoiceActionState.dispatchedUnverified,
      msg,
      evidence:
          'foreground=${canVerifyUi ? observedPkg : 'unverified'};delivery=${autoSend ? 'send_triggered' : 'draft_or_chat'}',
      data: {
        'recipient': displayName,
        'number': contactNumber,
        'packageName': targetPkg,
        'deliveryState': autoSend ? 'send_triggered' : 'draft_only',
      },
      startMs: startMs,
    );
  }
}
