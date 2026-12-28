part of 'voice_action_orchestrator.dart';

/// Extensión de mensajería universal verificada para [VoiceActionOrchestrator].
///
/// QUÉ HACE: ejecuta `open_chat`, `compose_message` y `send_message` en WhatsApp y
/// Telegram con contexto conversacional, navegación UI directa, desambiguación vocal
/// y confirmación obligatoria antes de cualquier envío real.
/// CÓMO FUNCIONA: detecta la app activa en pantalla si el usuario no dijo el canal,
/// prioriza [VoiceWhatsAppUiFallback] cuando la app está abierta, resuelve agenda con
/// `UnifiedContactResolver` y delega la entrega en `_deliverResolvedChat`.
/// POR QUÉ EXISTE: mantiene `voice_action_orchestrator.dart` y este módulo < 185 líneas (SRP).
extension _VoiceActionMessaging on VoiceActionOrchestrator {
  /// QUÉ HACE: coordina abrir un chat, preparar un borrador o iniciar un envío confirmado.
  Future<VoiceActionResult> _runMessaging(
    VoiceActionOperation op,
    int startMs, {
    String? resolvedDisplayName,
  }) async {
    final rawRecipient = (op.recipient ?? '').trim();
    final grounded = rawRecipient.isEmpty
        ? (world.activePerson ?? world.activeConversation)
        : (_grounding.resolve(rawRecipient, world) ?? rawRecipient);
    final text = (op.message ?? '').trim();
    final targetPkg = await _resolveTargetMessagingPackage(op.targetApp);
    final appLabel = VoiceMessagingAppHelper.appLabel(targetPkg);

    // Si ya hay un chat abierto y la orden solo pide escribir, confirma cabecera antes de redactar.
    if (rawRecipient.isEmpty &&
        op.kind == VoiceActionKind.composeMessage &&
        text.isNotEmpty) {
      final header = VoiceWhatsAppUiScanner.readActiveChatHeader(
        await NanoRuntimeApi.instance.agentDumpScreen(),
      );
      if (await VoiceWhatsAppUiFallback.typeInActiveField(text)) {
        if (header != null && header.isNotEmpty) {
          world.setActive(person: header, conversation: header);
        }
        world.lastAction = 'compose_in_active_chat';
        final targetLabel = header != null && header.isNotEmpty
            ? 'el chat de $header'
            : 'el chat actual';
        return _finalize(
          op,
          VoiceActionState.verified,
          'Escribí "$text" en $targetLabel.',
          evidence: 'input_text_active_chat',
          startMs: startMs,
        );
      }
    }

    if (grounded == null || grounded.isEmpty) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'No sé a qué contacto te refieres. Dime el nombre del destinatario.',
        evidence: 'ungrounded_recipient',
        startMs: startMs,
      );
    }

    // Navegación UI-first cuando WhatsApp o Telegram ya están en primer plano.
    final uiAppInForeground =
        VoiceMessagingAppHelper.supportsUiChatNavigation(targetPkg) &&
        op.kind != VoiceActionKind.sendMessage &&
        await VoiceWhatsAppUiFallback.isPackageInForeground(targetPkg);
    if (uiAppInForeground) {
      final direct = await _tryDirectUiChat(
        op,
        targetPkg,
        grounded,
        text,
        startMs,
        requireUnique: true,
      );
      if (direct != null) return direct;
    }

    final resolution = await _contacts.resolve(grounded);
    String contactNumber = '';
    String displayName = grounded;
    switch (resolution) {
      case ContactResolved(:final contact):
        contactNumber = contact.number;
        displayName = resolvedDisplayName ?? contact.name;
      case ContactAmbiguous(:final candidates):
        if (uiAppInForeground && grounded.split(RegExp(r'\s+')).length >= 2) {
          final direct = await _tryDirectUiChat(
            op,
            targetPkg,
            grounded,
            text,
            startMs,
            requireUnique: true,
          );
          if (direct != null) return direct;
        }
        final list = [
          for (var i = 0; i < candidates.length; i++) '${i + 1}: ${candidates[i].name}',
        ].join(', ');
        final prompt = 'Encontré varios "$grounded": $list. ¿Cuál eliges?';
        _pending = PendingVoiceConfirmation(
          operation: op.copyWith(targetApp: targetPkg),
          prompt: prompt,
          candidates: candidates,
        );
        return _finalize(
          op,
          VoiceActionState.waitingConfirmation,
          prompt,
          evidence: 'ambiguous_candidates=${candidates.length}',
          data: {'candidates': candidates.map((c) => c.name).toList()},
          startMs: startMs,
        );
      case ContactNotFound():
        if (op.kind != VoiceActionKind.sendMessage &&
            VoiceMessagingAppHelper.supportsUiChatNavigation(targetPkg)) {
          final uiFallback = await VoiceWhatsAppUiFallback.openChatInUi(
            packageName: targetPkg,
            query: grounded,
            text: text,
          );
          if (uiFallback.ok) {
            _pending = null;
            final matched = uiFallback.matchedLabel ?? grounded;
            world.setActive(app: targetPkg, person: matched, conversation: matched);
            world.lastAction = '${op.kind.name}:$matched';
            return _finalize(
              op,
              VoiceActionState.verified,
              uiFallback.message,
              evidence: 'ui_fallback_match=$matched',
              startMs: startMs,
            );
          }
          return _finalize(
            op,
            VoiceActionState.failed,
            uiFallback.message,
            evidence: 'contact_and_ui_not_found',
            startMs: startMs,
          );
        }
        final hasPerm = await _contacts.hasPermission();
        return _finalize(
          op,
          VoiceActionState.failed,
          hasPerm
              ? 'No encontré el contacto "$grounded" en tu agenda.'
              : 'Sin permiso de Contactos para buscar a "$grounded". Actívalo en Ajustes → Apps → NanoAI.',
          evidence: hasPerm ? 'contact_not_found' : 'contacts_permission_denied',
          startMs: startMs,
        );
    }

    if (op.kind == VoiceActionKind.sendMessage && text.isEmpty) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'Indica el texto exacto que quieres enviar a $displayName.',
        evidence: 'missing_message_text',
        startMs: startMs,
      );
    }

    if (op.kind == VoiceActionKind.sendMessage && !op.confirmed) {
      final prompt =
          '¿Confirmas enviar a $displayName por $appLabel: "$text"? Di sí para enviar o cancela.';
      _pending = PendingVoiceConfirmation(
        operation: op.copyWith(targetApp: targetPkg, recipient: contactNumber, message: text),
        prompt: prompt,
      );
      return _finalize(
        op,
        VoiceActionState.waitingConfirmation,
        prompt,
        evidence: 'awaiting_send_confirmation',
        data: {'recipient': displayName, 'app': appLabel, 'message': text},
        startMs: startMs,
      );
    }

    return _deliverResolvedChat(
      op: op,
      targetPkg: targetPkg,
      appLabel: appLabel,
      contactNumber: contactNumber,
      displayName: displayName,
      rawQuery: grounded,
      text: text,
      startMs: startMs,
    );
  }
}
