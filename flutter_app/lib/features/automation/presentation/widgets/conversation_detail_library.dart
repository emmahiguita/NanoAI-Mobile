// conversation_detail_library.dart
//
// QUÉ HACE:
// Conecta el detalle de la conversación con la biblioteca comercial de Nano y el despacho a WhatsApp.
//
// CÓMO FUNCIONA:
// - Resuelve la identidad del destinatario (número verificado o nombre como fallback dinámico).
// - Despliega BusinessDocumentLibraryDialog con selector y callback onSendToChat.
// - Transfiere los archivos mediante WhatsAppMediaShare respetando la accesibilidad y retorno automático.
//
// POR QUÉ:
// Evita bloquear envíos legítimos cuando el número no está en memoria local y mantiene el módulo < 200 líneas.

part of 'conversation_detail_sheet.dart';

extension ConversationDetailLibrary on _ConversationDetailSheetState {
  ({String contact, String name, String kind, bool verified})?
  _verifiedAttachmentRecipient() {
    final packageName = widget.item.packageName.toLowerCase();
    final rawName = widget.item.groupTitle?.trim().isNotEmpty == true
        ? widget.item.groupTitle!
        : widget.item.displayName;
    final name = _cleanName(rawName);
    if (!packageName.contains('whatsapp') || name.isEmpty) return null;

    final ids = [
      widget.item.conversationId,
      ...widget.item.conversationAliases,
    ];
    if (widget.item.isGroup) {
      final groupJid = ids
          .map(
            (id) => RegExp(
              r'(?:^|[/_:])([0-9-]+@g[.]us)$',
            ).firstMatch(id)?.group(1),
          )
          .whereType<String>()
          .firstOrNull;
      return (
        contact: groupJid ?? name,
        name: name,
        kind: 'group',
        verified: groupJid != null,
      );
    }

    final phone = ConversationPhoneResolver.resolve(
      conversationId: canonicalConversationId(widget.item.conversationId),
      displayName: name,
      lastMessage: widget.item.lastMessage,
      store: ref.read(conversationMemoryStoreProvider),
      personaContext: ref.read(personaContextProvider),
      deviceContacts: ref.read(allWhatsAppContactsProvider).valueOrNull,
    );
    if (phone != null && phone.length >= 7) {
      return (contact: phone, name: name, kind: 'direct', verified: true);
    }
    // Una clave t?cnica ya vinculada sirve aunque WhatsApp oculte el tel?fono.
    final jid = ids
        .map(
          (id) => RegExp(
            r'(?:^|[/_:])([0-9]+@(lid|s[.]whatsapp[.]net))$',
          ).firstMatch(id)?.group(1),
        )
        .whereType<String>()
        .firstOrNull;
    if (jid != null) {
      return (contact: jid, name: name, kind: 'direct', verified: true);
    }
    // Fallback dinámico: si no se cuenta con número formal en memoria, usamos
    // el nombre visual para que WhatsApp abra el selector o chat correspondiente.
    return (contact: name, name: name, kind: 'direct', verified: false);
  }

  Future<void> _showNanoLibrary() async {
    await ref.read(businessFactsNotifierProvider.notifier).ready;
    if (!mounted) return;
    final facts = ref.read(businessFactsNotifierProvider);
    await BusinessDocumentLibraryDialog.show(
      context,
      facts,
      initialSection: BusinessLibrarySection.documents,
      onSendToChat: _shareBusinessDocuments,
      onSendProductToChat: _shareStoreProduct,
    );
  }

  Future<void> _showStoreProducts() async {
    await ref.read(businessFactsNotifierProvider.notifier).ready;
    if (!mounted) return;
    final facts = ref.read(businessFactsNotifierProvider);
    await BusinessDocumentLibraryDialog.show(
      context,
      facts,
      initialSection: BusinessLibrarySection.store,
      onSendToChat: _shareBusinessDocuments,
      onSendProductToChat: _shareStoreProduct,
    );
  }

  Future<void> _shareBusinessDocuments(List<BusinessDocument> docs) async {
    // La biblioteca puede seguir abierta cuando el chat original ya se cerró.
    if (!mounted || docs.isEmpty || _busy) return;
    final caption = _inputController.text.trim();
    _safeSetState(() {
      _busy = true;
      _statusText = docs.length == 1
          ? 'Preparando ${docs.first.name}...'
          : 'Preparando ${docs.length} archivos...';
    });
    try {
      final recipient = _verifiedAttachmentRecipient();
      if (recipient == null) {
        _safeSetState(
          () => _statusText =
              'No se pudo determinar el destinatario para ${widget.item.displayName}.',
        );
        return;
      }
      const share = WhatsAppMediaShare();
      final returnsToNano = await share.isAccessibilityEnabled();
      bool ok = true;
      for (final doc in docs) {
        // No inicia el siguiente envío desde una pantalla desmontada.
        if (!mounted) return;
        final success = await share.shareFile(
          path: doc.file.path,
          contact: recipient.contact,
          caption: caption,
          packageName: widget.item.packageName,
          autoSend: true,
          recipientName: recipient.name,
          recipientKind: recipient.kind,
          recipientVerified: recipient.verified,
        );
        if (!success) ok = false;
      }
      _safeSetState(
        () => _statusText = !ok
            ? 'No se pudieron enviar algunos archivos.'
            : returnsToNano
            ? 'Automatización iniciada. Nano regresará tras pulsar Enviar.'
            : 'Archivo(s) abierto(s) en WhatsApp. Confirma Enviar allí para completar.',
      );
    } catch (_) {
      _safeSetState(
        () => _statusText =
            'No se pudieron compartir los archivos. Intenta de nuevo.',
      );
    } finally {
      _safeSetState(() => _busy = false);
    }
  }
}
