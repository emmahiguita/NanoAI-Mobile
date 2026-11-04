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
        // 0. Selector de destinatarios sincronizados
        NanoMultimediaRecipientBar(
          recipients: _draft.recipients,
          compact: widget.compact,
          onRecipientsChanged: (list) =>
              _updateDraft(_draft.copyWith(recipients: list)),
        ),

        // 1. Tarjeta de vista previa si hay un archivo seleccionado
        if (_draft.hasAttachment)
          NanoMultimediaPreviewCard(
            draft: _draft,
            compact: widget.compact,
            onRemove: () =>
                _updateDraft(_draft.copyWith(clearAttachment: true)),
          ),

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

        // 3. Barra de acciones multimedia y botón de envío
        NanoMultimediaActionBar(
          compact: widget.compact,
          busy: _busy,
          canSend: _draft.canDispatch,
          onCamera: () =>
              _handleMediaSelection(widget.pickerGateway.capturePhoto),
          onPhotos: () => _handleMediaSelection(widget.pickerGateway.pickImage),
          onVideo: () => _handleMediaSelection(widget.pickerGateway.pickVideo),
          onAudio: () => _handleMediaSelection(widget.pickerGateway.pickAudio),
          onDocument: () =>
              _handleMediaSelection(widget.pickerGateway.pickDocument),
          onSend: _handleSend,
        ),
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
}
