part of 'chat_screen.dart';

// chat_screen_composer.part.dart — Barra de redacción Liquid Glass Dock estilo iOS.
// QUÉ HACE: Renderiza la cápsula flotante de redacción sin bordes con botón (+), campo, mic y enviar.
// CÓMO FUNCIONA: Despeja la altura del dock inferior cuando no hay teclado y se ajusta suavemente.
// POR QUÉ: Evita solapamiento con la navegación inferior, distorsiones de altura y respeta < 190 líneas.

extension _ChatScreenComposer on _ChatScreenState {
  /// Conserva el compositor existente; borderWidth cero omite el marco del cristal.
  Widget _buildComposerBar(
    BuildContext context,
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors, {
    bool compact = false,
  }) {
    final hasText = _textController.text.trim().isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final keyboardVisible = media.viewInsets.bottom > 0;
    final reduceMotion = media.disableAnimations;

    // QUÉ: Despeje ergonómico para situar la fila por encima de la barra de navegación.
    // CÓMO: Cuando el dock está visible (sin teclado), añade reserva de 74dp (portrait) o 66dp.
    // Con teclado activo, la reserva pasa a 0 para situarse inmediatamente sobre el teclado.
    final dockReserve = keyboardVisible ? 0.0 : (compact ? 66.0 : 74.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Tira de archivos adjuntos en pastillas flotantes
        if (state.attachments.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: _AttachmentPillsStrip(
              attachments: state.attachments,
              onRemove: notifier.removeAttachment,
            ),
          ),

        // iOS Liquid Glass Dock con elevación sobre la barra de navegación
        AnimatedPadding(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(
            compact ? 8 : 12,
            2,
            compact ? 8 : 12,
            (compact ? 6 : 8) + dockReserve,
          ),
          child: SafeArea(
            top: false,
            bottom: keyboardVisible,
            child: GlassSurface(
              radius: 28,
              blur: 28,
              opacity: isDark ? 0.42 : 0.62,
              borderWidth: 0.0,
              interactive: false,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 10,
                vertical: compact ? 4 : 5,
              ),
              child: SizedBox(
                height: compact ? 40 : 46,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 1. Botón (+) Circular Liquid Glass con CupertinoIcons.plus
                    Semantics(
                      label: 'Adjuntos y herramientas',
                      button: true,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: state.generating
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  _attachFile();
                                },
                          child: Container(
                            width: compact ? 30 : 34,
                            height: compact ? 30 : 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.surfaceVariant.withValues(
                                alpha: isDark ? 0.35 : 0.55,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                CupertinoIcons.plus,
                                color: colors.onSurface,
                                size: compact ? 16 : 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // 2. Campo de texto limpio, ergonómico y fluido
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        focusNode: _focusNode,
                        minLines: 1,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          color: colors.onSurface,
                          letterSpacing: -0.1,
                        ),
                        cursorColor: colors.primary,
                        decoration: InputDecoration(
                          hintText: 'Escribe un mensaje...',
                          hintStyle: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.70,
                            ),
                          ),
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                        ),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (text) {
                          if (text.trim().isNotEmpty && !state.generating) {
                            notifier.send(text.trim());
                            _textController.clear();
                            setState(() => _dictatedText = '');
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 4),

                    // 3. Botón Micrófono
                    _buildComposerMicButton(compact: compact, colors: colors),
                    const SizedBox(width: 4),

                    // 4. Botón Enviar Compacto
                    _buildComposerSendButton(
                      isGenerating: state.generating,
                      hasText: hasText,
                      compact: compact,
                      isDark: isDark,
                      colors: colors,
                      onStop: notifier.stop,
                      onSend: notifier.send,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
