part of 'conversation_detail_sheet.dart';

/// [ConversationDetailAttachmentsShare]
/// QUÉ HACE: Despacha y persiste archivos adjuntos del catálogo y del selector del sistema.
/// CÓMO FUNCIONA: Usa FilePicker y registra la salida en ConversationMemoryStore.
/// POR QUÉ: Permite seleccionar y enviar fotos, videos, PDFs y notas de voz sin bloqueos (< 110 líneas).
extension ConversationDetailAttachmentsShare on _ConversationDetailSheetState {
  /// Selecciona uno o varios archivos del sistema y los despacha secuencialmente.
  /// Usa `allowMultiple: true` para no descartar imágenes adicionales y espera
  /// la confirmación de `WhatsAppSendMonitor` entre cada envío.
  Future<void> _pickAndShareMedia({
    required FileType type,
    List<String>? allowedExtensions,
    required String label,
  }) async {
    if (!mounted || _busy) return;
    _safeSetState(() => _busy = true);
    try {
      const share = WhatsAppMediaShare();
      final picked = await FilePicker.pickFiles(
        type: type,
        allowedExtensions: allowedExtensions,
        allowMultiple: true,
      );
      final files =
          picked?.files.where((f) => f.path != null).toList() ?? const [];
      if (!mounted || files.isEmpty) return;

      final recipient = _verifiedAttachmentRecipient();
      if (recipient == null) {
        _safeSetState(
          () => _statusText =
              'No se pudo determinar el destinatario para ${widget.item.displayName}.',
        );
        return;
      }

      final caption = _inputController.text.trim();
      for (var i = 0; i < files.length; i++) {
        if (!mounted) return;
        final file = files[i];
        _safeSetState(
          () => _statusText = files.length == 1
              ? 'Preparando $label para compartir...'
              : 'Preparando $label ${i + 1} de ${files.length}...',
        );
        final stablePath = await share.copyToCatalog(
          file.path!,
          category: NanoMediaCategory.forFileName(file.name),
        );
        if (stablePath == null) {
          _safeSetState(
            () => _statusText = 'No se pudo preparar el archivo para WhatsApp.',
          );
          return;
        }
        if (!mounted) return;
        final ok = await _shareChatAttachment(
          path: stablePath,
          caption: i == 0 ? caption : '',
          contact: recipient.contact,
          name: recipient.name,
          kind: recipient.kind,
          verified: recipient.verified,
        );
        if (!ok) return;
      }
    } catch (e) {
      _safeSetState(() => _statusText = 'Error al adjuntar $label: $e');
    } finally {
      _safeSetState(() => _busy = false);
    }
  }

  /// Abre el archivo para revisi?n o confirma un ?nico despacho autom?tico.
  Future<bool> _shareChatAttachment({
    required String path,
    required String caption,
    required String contact,
    required String name,
    required String kind,
    required bool verified,
  }) async {
    const share = WhatsAppMediaShare();
    final autoSend = verified && await share.isAccessibilityEnabled();
    if (!mounted) return false;
    Future<bool> launch() => share.shareFile(
      path: path,
      contact: contact,
      caption: caption,
      packageName: widget.item.packageName,
      autoSend: autoSend,
      recipientName: name,
      recipientKind: kind,
      recipientVerified: verified,
    );

    final opened = autoSend
        ? await WhatsAppSendMonitor().launchAndWait(
            launch,
            recipient: name,
            action: 'Enviar archivo',
            packageName: widget.item.packageName,
          )
        : await launch();
    if (!mounted) return opened;
    if (opened && autoSend) _recordSharedMedia(path, caption);
    _safeSetState(() {
      _statusText = !opened
          ? 'No se pudo abrir el archivo en WhatsApp.'
          : autoSend
          ? 'Archivo despachado. Entrega sin confirmar.'
          : 'Archivo abierto en WhatsApp. Confirma allí el destinatario y el envío.';
    });
    return opened;
  }

  /// Registra el archivo enviado en el historial observable del chat.
  void _recordSharedMedia(String path, String caption) {
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final memoryStore = ref.read(conversationMemoryStoreProvider);
      final textToSend = LocalAttachmentHistory.dispatchedBody(path, caption);

      memoryStore.appendOutbound(
        canonicalConversationId(widget.item.conversationId),
        textToSend,
        kind: ConversationMemoryEntryKind.outboundDispatched,
        atMs: nowMs,
      );

      ref.read(conversationHubVersionProvider.notifier).state++;
      _inputController.clear();
    } catch (_) {}
  }

  /// Selecciona y comparte una nota de voz de audio (.opus, .m4a, .mp3, etc.).
  Future<void> _attachVoiceNote() => _pickAndShareMedia(
    type: FileType.custom,
    allowedExtensions: const ['opus', 'm4a', 'mp3', 'ogg', 'wav', 'aac'],
    label: 'nota de voz',
  );

  /// Abre el compositor multimedia unificado con vista previa y selección directa.
  Future<void> _openMultimediaComposerPro() async {
    final recipient = _verifiedAttachmentRecipient();
    final defaultName = recipient?.name ?? widget.item.displayName;
    await NanoMultimediaComposerModal.show(
      context,
      title: 'Compositor multimedia',
      recipientName: defaultName,
      initialText: _inputController.text,
      dispatcher: FunctionalMultimediaDispatcher((draft) async {
        if (draft.hasAttachment && draft.filePath != null) {
          final customTargets = draft.recipients
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          final isMultiOrCustom =
              customTargets.length > 1 ||
              (customTargets.length == 1 &&
                  customTargets.first.toLowerCase() !=
                      defaultName.trim().toLowerCase());
          final contactTarget = isMultiOrCustom
              ? customTargets.join(', ')
              : (recipient?.contact ?? defaultName);
          final aliasTarget = isMultiOrCustom
              ? customTargets.join(', ')
              : (recipient?.name ?? defaultName);
          return _shareChatAttachment(
            path: draft.filePath!,
            caption: draft.text,
            contact: contactTarget,
            name: aliasTarget,
            kind: isMultiOrCustom ? 'direct' : (recipient?.kind ?? 'direct'),
            verified: !isMultiOrCustom && (recipient?.verified ?? false),
          );
        } else if (draft.text.trim().isNotEmpty) {
          _inputController.text = draft.text;
          await _sendReply();
          return true;
        }
        return false;
      }),
    );
  }
}
