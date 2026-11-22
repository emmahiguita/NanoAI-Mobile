part of 'conversation_detail_sheet.dart';

/// Resuelve un destino individual y abre ?nicamente el chat seleccionado.
extension ConversationDetailDirectSender on _ConversationDetailSheetState {
  /// Conserva el texto en Nano cuando WhatsApp solo recibe un borrador.
  Future<bool> _sendDirectFallback({
    required String text,
    required WhatsAppMediaShare share,
    required bool hasA11y,
    required String conversationId,
  }) async {
    final memoryStore = ref.read(conversationMemoryStoreProvider);
    final personaContext = ref.read(personaContextProvider);
    final whatsAppContacts = ref.read(allWhatsAppContactsProvider).valueOrNull;

    final phoneDigits = ConversationPhoneResolver.resolve(
      conversationId: conversationId,
      displayName: widget.item.displayName,
      lastMessage: widget.item.lastMessage,
      store: memoryStore,
      personaContext: personaContext,
      deviceContacts: whatsAppContacts,
    );

    // Extrae JID/LID si no hay teléfono directo (ej. chats con privacidad @lid o @s.whatsapp.net)
    String? directJid;
    for (final raw in [conversationId, ...widget.item.conversationAliases]) {
      final match = RegExp(
        r'[\w.\-]+@(s\.whatsapp\.net|lid)',
        caseSensitive: false,
      ).firstMatch(raw);
      if (match != null) {
        directJid = match.group(0);
        break;
      }
    }

    final targetContact = (phoneDigits != null && phoneDigits.length >= 7)
        ? phoneDigits
        : directJid;

    // 2. Si disponemos de teléfono o JID, abre el chat con auto-envío o manual.
    if (targetContact != null && targetContact.isNotEmpty) {
      final contact = targetContact;
      final expected = widget.item.displayName.isNotEmpty
          ? widget.item.displayName
          : null;
      if (hasA11y) {
        if (mounted) {
          setState(
            () => _statusText = '⚡ Despachando con retorno automático...',
          );
        }
        final ok = await WhatsAppSendMonitor().launchAndWait(
          () => share.openChat(
            contact: contact,
            text: text,
            packageName: widget.item.packageName,
            autoSend: true,
            expectedAlias: expected,
          ),
          recipient: widget.item.displayName,
          packageName: widget.item.packageName,
        );
        if (mounted) {
          setState(() {
            _statusText = ok
                ? 'Mensaje despachado con retorno automático a Nano'
                : 'No se pudo abrir el chat de WhatsApp';
          });
        }
        return ok;
      }

      final opened = await share.openChat(
        contact: contact,
        text: text,
        packageName: widget.item.packageName,
        autoSend: false,
        expectedAlias: expected,
      );
      if (mounted) {
        setState(() {
          _statusText = opened
              ? 'Borrador abierto en WhatsApp; confirma all? el env?o'
              : 'No se pudo abrir WhatsApp';
        });
      }
      return false;
    }

    // 3. En iOS sin teléfono/JID, abre WhatsApp Web integrado con el borrador copiado.
    if (Platform.isIOS) {
      await _openWhatsAppWebFallback(text);
      return false;
    }
    if (mounted) {
      setState(() {
        _statusText =
            'No se encontró un número o identificador de WhatsApp válido para este contacto. '
            'Selecciona un contacto con teléfono o abre el chat manualmente.';
      });
    }
    return false;
  }
}
