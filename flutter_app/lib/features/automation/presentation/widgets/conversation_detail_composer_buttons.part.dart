part of 'conversation_detail_sheet.dart';

/// [ConversationDetailComposerButtons] — Botones auxiliares conectados al tema real del sistema (< 195 líneas).
extension ConversationDetailComposerButtons on _ConversationDetailSheetState {
  /// Botón oficial con el emblema de búho Nano AI para sugerencias inteligentes.
  Widget _buildOwlAiButton(AutomationVisualPalette visual, {double size = 36}) {
    final isDark = visual.isDark;
    final colors = visual.resolvedColors;
    final iconDim = (size * 0.64).roundToDouble();

    return Semantics(
      key: const ValueKey('ai_suggest'),
      label: 'Sugerir con Nano IA',
      button: true,
      child: GestureDetector(
        onTap: _busy
            ? null
            : () {
                HapticFeedback.lightImpact();
                _generateAiSuggestion();
              },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? colors.surfaceVariant.withValues(alpha: 0.60)
                : colors.surface.withValues(alpha: 0.90),
            border: Border.all(
              color: visual.accent.withValues(alpha: 0.40),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: visual.accent.withValues(alpha: isDark ? 0.28 : 0.16),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_busy)
                  SizedBox(
                    width: size - 4,
                    height: size - 4,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: visual.accent,
                    ),
                  ),
                NanoOwlVectorIcon(
                  width: iconDim,
                  height: (iconDim * 0.84).roundToDouble(),
                  color: isDark ? Colors.white : Colors.black,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Botón para grabar o enviar notas de voz con el micrófono del sistema.
  Widget _buildVoiceNoteButton(AutomationVisualPalette visual, {double size = 36}) {
    final colors = visual.resolvedColors;
    final isRec = _isRecordingVoiceNote;
    final iconDim = (size * 0.50).roundToDouble();

    return Semantics(
      key: const ValueKey('voice_note_button'),
      label: isRec ? 'Enviar nota de voz' : 'Grabar nota de voz',
      button: true,
      child: GestureDetector(
        onTap: _busy ? null : _handleVoiceNoteTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isRec
                ? const Color(0xFFEF4444)
                : (visual.isDark
                      ? colors.surfaceVariant.withValues(alpha: 0.60)
                      : colors.surface.withValues(alpha: 0.90)),
            border: Border.all(
              color: isRec
                  ? Colors.white.withValues(alpha: 0.80)
                  : visual.accent.withValues(alpha: 0.40),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isRec
                    ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                    : visual.accent.withValues(
                        alpha: visual.isDark ? 0.28 : 0.16,
                      ),
                blurRadius: isRec ? 12 : 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              isRec ? CupertinoIcons.arrow_up : CupertinoIcons.mic_fill,
              size: iconDim,
              color: isRec ? Colors.white : visual.accent,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIosComposerButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback? onTap,
    double size = 36,
    double iconSize = 22,
  }) {
    return Semantics(
      key: key,
      label: tooltip,
      button: true,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        icon: Icon(
          icon,
          size: iconSize,
          color: onTap == null ? color.withValues(alpha: 0.4) : color,
        ),
        onPressed: onTap,
      ),
    );
  }

  /// Envía la respuesta con la acción compartida del chat.
  Widget _buildIosSendButton({double size = 36}) => MessagingChatSendButton(
    key: const ValueKey('send_active'),
    busy: _busy,
    size: size,
    onSend: () {
      HapticFeedback.lightImpact();
      _sendReply();
    },
  );
}
