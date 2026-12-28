part of 'conversation_detail_sheet.dart';

/// Alternativa iOS y multicanal basada en el puente integrado de WhatsApp Web.
extension ConversationDetailWebSender on _ConversationDetailSheetState {
  /// Intenta despachar el mensaje directamente desde el WebView de WhatsApp Web
  /// (por número internacional en chats 1:1 o por título visible en grupos/alias).
  Future<bool> _tryWhatsAppWebBridgeSend(
    String text,
    String conversationId,
  ) async {
    if (!whatsAppWebBridgeController.currentSession.isConnected) {
      return false;
    }
    final phoneDigits = widget.item.isGroup
        ? null
        : ConversationPhoneResolver.resolve(
            conversationId: conversationId,
            displayName: widget.item.displayName,
            lastMessage: widget.item.lastMessage,
            store: ref.read(conversationMemoryStoreProvider),
            personaContext: ref.read(personaContextProvider),
            deviceContacts: ref.read(allWhatsAppContactsProvider).valueOrNull,
          );
    if (mounted) {
      setState(() => _statusText = 'Enviando vía WhatsApp Web integrado...');
    }
    var sent = false;
    if (phoneDigits != null && phoneDigits.length >= 7) {
      sent = await whatsAppWebBridgeController.sendText(
        text,
        recipientPhone: phoneDigits,
      );
    } else if (widget.item.displayName.trim().isNotEmpty) {
      // Solo recurre a título cuando no existe teléfono verificable (grupos/alias);
      // evita reintentar por título un envío bloqueado por Kill Switch, Opt-Out o cadencia.
      sent = await whatsAppWebBridgeController.sendTextByTitle(
        text,
        chatTitle: widget.item.displayName,
      );
    }
    if (!mounted) return sent;
    if (sent) {
      _inputController.clear();
      setState(
        () => _statusText =
            'Acción de envío despachada en WhatsApp Web (entrega no verificada)',
      );
    }
    return sent;
  }

  /// Abre el chat dentro de WhatsApp Web integrado (copia el borrador en iOS).
  Future<void> _openWhatsAppWebFallback(String text) async {
    if (text.trim().isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: text.trim()));
    }
    if (!mounted) return;
    setState(
      () => _statusText =
          'Abriendo WhatsApp Web integrado (borrador copiado al portapapeles)',
    );
    final alias = widget.item.conversationAliases.isNotEmpty
        ? widget.item.conversationAliases.first
        : null;
    await WhatsAppWebScreen.navigateTo(
      context,
      chatTitle: widget.item.displayName,
      chatAlias: alias,
    );
  }

  /// Diálogo de confirmación para grupos sin RemoteInput (ofrece WhatsApp Web en iOS).
  Future<bool> _confirmGroupFallback(String text) async {
    if (Platform.isIOS) {
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Continuar respuesta en iOS'),
          content: const Text(
            'En iOS puedes responder este grupo desde WhatsApp Web integrado dentro de Nano o abrir la app de WhatsApp.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('keep'),
              child: const Text('Conservar borrador'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('shortcut'),
              child: const Text('Atajo iOS'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('app'),
              child: const Text('App WhatsApp'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('web'),
              child: const Text('WhatsApp Web'),
            ),
          ],
        ),
      );
      if (!mounted) return false;
      if (choice == 'shortcut') {
        final ok = await const IosShortcutsBridge().sendWhatsAppViaShortcut(
          recipient: widget.item.displayName,
          message: text,
        );
        if (mounted) {
          setState(() => _statusText = ok
              ? 'Atajo iOS ejecutado (NanoWhatsApp)'
              : 'Crea el atajo "NanoWhatsApp" en la app Atajos de iOS');
        }
        return false;
      }
      if (choice == 'web') {
        await _openWhatsAppWebFallback(text);
        return false;
      }
      if (choice != 'app') {
        setState(() => _statusText = 'Borrador conservado en el editor.');
        return false;
      }
      return true;
    }

    final allowOpening = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Respuesta directa no disponible'),
        content: const Text(
          'Nano no encontró una acción de respuesta verificable para este '
          'chat. Puedes conservar el borrador o continuar en WhatsApp.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Conservar borrador'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continuar en WhatsApp'),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    if (allowOpening != true) {
      setState(() => _statusText = 'Borrador conservado en el editor.');
      return false;
    }
    return true;
  }
}
