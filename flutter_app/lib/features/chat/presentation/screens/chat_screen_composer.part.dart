part of 'chat_screen.dart';

extension _ChatScreenComposer on _ChatScreenState {
  /// Mantiene adjuntos y borrador de chat separados de la entrada de consola.
  Widget _buildComposerBar(
    BuildContext context,
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors, {
    required bool compact,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomInset = (compact ? NanoSpacing.xs : NanoSpacing.sm) + safeBottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(NanoSpacing.md, NanoSpacing.xs, NanoSpacing.md, bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
            curve: NanoMotionCurves.emphasized,
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_conversationActive || _listening)
                  ChatLiveVoiceBar(
                    audioLevel: notifier.liveVoiceAudioLevel,
                    statusText: notifier.liveVoiceStatusText,
                    isConversationActive: _conversationActive,
                    onStop: _conversationActive ? _toggleConversation : _toggleMic,
                  ),
                if (state.attachments.isNotEmpty) ...[
                  _AttachmentPillsStrip(
                    attachments: state.attachments,
                    onRemove: notifier.removeAttachment,
                  ),
                  const SizedBox(height: NanoSpacing.xs),
                ],
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _textController,
                  builder: (context, val, _) {
                    if (val.text.trim().isNotEmpty || state.generating) {
                      return const SizedBox.shrink();
                    }
                    return _buildComposerQuickPrompts(context, notifier, colors);
                  },
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: NanoShapes.large,
            ),
            child: Padding(
              padding: const EdgeInsets.all(NanoSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Builder(
                    builder: (btnContext) => _composerAction(
                      icon: CupertinoIcons.plus,
                      label: 'Adjuntar',
                      foreground: colors.onSurface,
                      onPressed: state.generating
                          ? null
                          : () => _attachFile(btnContext),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      minLines: 1,
                      maxLines: compact ? 2 : 4,
                      enableSuggestions: true,
                      autocorrect: true,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.onSurface,
                      ),
                      cursorColor: colors.onSurface,
                      decoration: InputDecoration(
                        hintText: _conversationActive
                            ? 'Conversación por voz'
                            : _listening
                            ? 'Escuchando…'
                            : 'Mensaje a Nano',
                        hintStyle: TextStyle(color: colors.onSurfaceVariant),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: NanoSpacing.xs,
                          vertical: NanoSpacing.md,
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _textController,
                    builder: (context, value, _) => _composerControls(
                      state,
                      notifier,
                      colors,
                      hasText: value.text.trim().isNotEmpty,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Coloca el comando elegido delante del borrador para que pueda revisarse.
  void _insertToolCommand(String command) {
    final draft = _textController.text.trimLeft();
    final text = draft.isEmpty ? command : '$command $draft';
    _textController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (!_isReadingMode) _focusNode.requestFocus();
  }

  /// Envía el borrador por el mismo enrutador de chat, herramientas y modelos.
  void _sendComposerMessage(ChatNotifier notifier) {
    final text = _textController.text.trim();
    if (text.isEmpty || ref.read(chatProvider).generating) return;
    notifier.send(text);
    _textController.clear();
    setState(() => _dictatedText = '');
  }

  /// Tira deslizable de accesos rápidos con iconos vectoriales reales (sin emojis).
  Widget _buildComposerQuickPrompts(
    BuildContext context,
    ChatNotifier notifier,
    NanoColors colors,
  ) {
    const prompts = [
      (CupertinoIcons.battery_charging, 'Estado hardware', '¿Cómo está la batería, CPU y temperatura del teléfono?'),
      (CupertinoIcons.cloud_sun, 'Clima y radar', '¿Cómo está el radar meteorológico y clima actual?'),
      (CupertinoIcons.chat_bubble_2, 'WhatsApp', '¿Cuáles son los mensajes más recientes del Centro de Mensajería?'),
      (CupertinoIcons.chevron_left_slash_chevron_right, 'Terminal CLI', 'Explícame qué comandos rápidos puedo ejecutar en el Terminal de Nano.'),
      (CupertinoIcons.speedometer, 'Rendimiento TPS', 'Analiza el rendimiento actual de inferencia y uso de memoria.'),
    ];
    final chipBg = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in prompts)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  avatar: Icon(p.$1, size: 13.5, color: colors.onSurfaceVariant),
                  label: Text(
                    p.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  backgroundColor: chipBg,
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.35)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _textController.text = p.$3;
                    _sendComposerMessage(notifier);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
