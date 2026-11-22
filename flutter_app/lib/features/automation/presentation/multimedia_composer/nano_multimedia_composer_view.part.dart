part of 'nano_multimedia_composer.dart';

/// Presentacion compacta separada del ciclo de vida del borrador.
extension _NanoMultimediaComposerView on _NanoMultimediaComposerState {
  /// Usa una sola superficie y conserva las acciones reales del compositor.
  Widget _buildComposer(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildRecipientBar(),
        if (_draft.hasAttachment) _buildAttachmentPreview(),

        // 2. Campo de texto adaptativo
        TextField(
          controller: _textController,
          enabled: !_busy,
          minLines: 1,
          maxLines: widget.compact ? 3 : 5,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(
            fontSize: widget.compact ? 13.5 : 14.5,
            color: isDark ? Colors.white : Colors.black87,
          ),
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: TextStyle(
              fontSize: widget.compact ? 13 : 14,
              color: isDark ? Colors.white38 : Colors.black38,
            ),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 8 : 10,
              vertical: widget.compact ? 8 : 10,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),

        const SizedBox(height: 6),

        _buildActions(),
      ],
    );
    if (widget.embedded) return content;
    return GlassSurface(
      interactive: false,
      radius: widget.compact ? 18 : 24,
      padding: EdgeInsets.all(widget.compact ? 8 : 12),
      child: content,
    );
  }

  /// Mantiene una sola selección de destinatarios en las dos presentaciones.
  Widget _buildRecipientBar() => NanoMultimediaRecipientBar(
    recipients: _draft.recipients,
    compact: widget.compact,
    enabled: !_busy || widget.chatTitle == null,
    onRecipientsChanged: (list) =>
        _updateDraft(_draft.copyWith(recipients: list)),
  );

  /// Muestra el adjunto preparado y permite quitarlo mientras se edita.
  Widget _buildAttachmentPreview() => NanoMultimediaPreviewCard(
    draft: _draft,
    compact: widget.compact,
    onRemove: _busy && widget.chatTitle != null
        ? null
        : () => _updateDraft(_draft.copyWith(clearAttachment: true)),
  );

  /// Conecta ambos diseños a los mismos selectores y al mismo despachador.
  Widget _buildActions({Widget? editor}) => NanoMultimediaActionBar(
    compact: widget.compact,
    editor: editor,
    onCatalogItem: editor == null ? null : _pickCatalogItem,
    busy: _busy,
    canSend:
        _draft.canDispatch &&
        (widget.chatTitle == null || _draft.recipients.isNotEmpty),
    onCamera: () => _handleMediaSelection(widget.pickerGateway.capturePhoto),
    onPhotos: () => _handleMediaSelection(widget.pickerGateway.pickImage),
    onVideo: () => _handleMediaSelection(widget.pickerGateway.pickVideo),
    onAudio: () => _handleMediaSelection(widget.pickerGateway.pickAudio),
    onDocument: () => _handleMediaSelection(widget.pickerGateway.pickDocument),
    onSend: _handleSend,
  );
}
