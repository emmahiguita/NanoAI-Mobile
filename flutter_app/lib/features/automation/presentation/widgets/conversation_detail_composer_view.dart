part of 'conversation_detail_sheet.dart';

/// [ConversationDetailComposerView] — Barra de redacción estilo iOS Liquid Glass (< 160 líneas).
// QUÉ HACE: Renderiza la fila de redacción con botón (+), campo de texto esmerilado, nota de voz en vivo y envío.
// CÓMO FUNCIONA: Conmuta entre el campo de texto y la barra de grabación activa con temporizador y descarte.
// POR QUÉ: Divide la lógica de diseño para respetar el principio de responsabilidad única y límite < 200 líneas.
extension ConversationDetailComposerView on _ConversationDetailSheetState {
  Widget _buildComposerRow(AutomationVisualPalette visual) {
    if (_isRecordingVoiceNote) {
      return _buildVoiceRecordingRow(visual);
    }

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _inputController,
      builder: (context, value, _) => LayoutBuilder(
        builder: (context, constraints) {
          final hasText = value.text.trim().isNotEmpty;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _buildIosComposerButton(
                icon: CupertinoIcons.plus_circle_fill,
                tooltip: 'Adjuntar',
                color: visual.textMuted,
                onTap: _busy ? null : _showAttachmentMenu,
                size: 34,
                iconSize: 24,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: MessagingChatMessageField(
                  controller: _inputController,
                  enabled: !_busy,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                decoration: BoxDecoration(
                  color: visual.isDark
                      ? visual.resolvedColors.surfaceVariant.withValues(alpha: 0.35)
                      : visual.resolvedColors.surface.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: visual.outline.withValues(alpha: 0.25),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildOwlAiButton(visual, size: 32),
                    const SizedBox(width: 4),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: hasText
                          ? _buildIosSendButton(size: 32)
                          : _buildVoiceNoteButton(visual, size: 32),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Barra de grabación activa con contador de tiempo y opción de cancelar.
  Widget _buildVoiceRecordingRow(AutomationVisualPalette visual) {
    final min = (_recordingSeconds ~/ 60).toString();
    final sec = (_recordingSeconds % 60).toString().padLeft(2, '0');

    return Row(
      children: [
        IconButton(
          tooltip: 'Descartar nota de voz',
          icon: const Icon(
            CupertinoIcons.trash,
            color: Color(0xFFEF4444),
            size: 22,
          ),
          onPressed: _busy ? null : _cancelRecordingVoiceNote,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(
                0xFFEF4444,
              ).withValues(alpha: visual.isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFEF4444).withValues(alpha: 0.40),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.circle_fill,
                  color: Color(0xFFEF4444),
                  size: 10,
                ),
                const SizedBox(width: 8),
                Text(
                  '$min:$sec',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFEF4444),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Grabando nota de voz...',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: visual.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        _buildVoiceNoteButton(visual),
      ],
    );
  }
}
