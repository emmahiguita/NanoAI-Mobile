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
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;
    final sideInset = width < 600 ? 12.0 : NanoSpacing.md;
    final bottomInset =
        (compact ? NanoSpacing.xs : (isWide ? NanoSpacing.md : NanoSpacing.sm)) +
        safeBottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(sideInset, NanoSpacing.xs, sideInset, bottomInset),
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
                // Muestra accesos rápidos solo en chat vacío para no apilarlos sobre follow-ups.
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _textController,
                  builder: (context, val, _) {
                    if (state.messages.isNotEmpty ||
                        val.text.trim().isNotEmpty ||
                        state.generating) {
                      return const SizedBox.shrink();
                    }
                    return ChatComposerQuickPrompts(
                      colors: colors,
                      onPromptSelected: (promptText) {
                        _textController.text = promptText;
                        _sendComposerMessage(notifier);
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: isDark ? 0.24 : 0.36),
                width: 0.85,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
                    child: Focus(
                      // En escritorio: Enter envía, Shift+Enter inserta salto de línea,
                      // Ctrl+J alterna Terminal integrada y Esc detiene generación activa.
                      onKeyEvent: (node, event) {
                        if (event is! KeyDownEvent) return KeyEventResult.ignored;
                        final platform = Theme.of(context).platform;
                        final isDesktop =
                            platform == TargetPlatform.windows ||
                            platform == TargetPlatform.linux ||
                            platform == TargetPlatform.macOS;
                        if (!isDesktop) return KeyEventResult.ignored;
                        final keys = HardwareKeyboard.instance.logicalKeysPressed;
                        final ctrl = keys.contains(LogicalKeyboardKey.controlLeft) ||
                            keys.contains(LogicalKeyboardKey.controlRight);
                        final shift = keys.contains(LogicalKeyboardKey.shiftLeft) ||
                            keys.contains(LogicalKeyboardKey.shiftRight);
                        if (event.logicalKey == LogicalKeyboardKey.enter && !shift) {
                          _sendComposerMessage(notifier);
                          return KeyEventResult.handled;
                        }
                        if (ctrl && event.logicalKey == LogicalKeyboardKey.keyJ) {
                          setState(() => _desktopTerminalOpen = !_desktopTerminalOpen);
                          return KeyEventResult.handled;
                        }
                        if (event.logicalKey == LogicalKeyboardKey.escape && state.generating) {
                          notifier.stop();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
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

  /// Envía el borrador (o solo adjuntos) por el mismo enrutador de chat y modelos.
  void _sendComposerMessage(ChatNotifier notifier) {
    final text = _textController.text.trim();
    final chatState = ref.read(chatProvider);
    if ((text.isEmpty && chatState.attachments.isEmpty) || chatState.generating) {
      return;
    }
    notifier.send(text);
    _textController.clear();
    setState(() => _dictatedText = '');
  }
}
