part of 'chat_screen.dart';

/// Comparte el cuerpo de mensajes y el compositor entre la vista vertical y horizontal.
///
/// Calcula el ancho disponible, activa el dock con el breakpoint compartido y delega la cabecera a `NanoScreenShell`.
/// Muestra los chips de
/// sugerencia únicamente en la última respuesta completada del asistente.
extension _ChatScreenViewport on _ChatScreenState {
  /// Mantiene el historial y el editor montados mientras cambia el ancho del terminal.
  Widget _buildChatViewport(
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors,
    ApiProviderConnection? cloud,
  ) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = NanoBreakpoints.isShort(constraints.maxHeight);
          final width = constraints.maxWidth;
          final isDesktopWidth = width >= 960;
          final showTerminalSplit = isDesktopWidth && _terminalOpen;
          final showMobileTerminal = !isDesktopWidth && _terminalOpen;
          final chatColumnWidth = showTerminalSplit ? width * 0.55 : width;
          // Da más ancho a respuestas y compositor en escritorio sin estirar ultrawide.
          final maxWidth = chatColumnWidth <= NanoBreakpoints.compactMax
              ? chatColumnWidth
              : chatColumnWidth.clamp(0.0, 1040.0).toDouble();
          final horizontalPadding = showTerminalSplit
              ? 12.0
              : (width < 600 ? 10.0 : 14.0);
          final dividerColor = colors.outlineVariant.withValues(alpha: 0.16);
          final chatBody = Column(
            children: [
              Divider(height: 1, thickness: 0.7, color: dividerColor),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: _messageList(
                      state,
                      notifier,
                      bottomPadding: 4,
                      emptyBottomPadding: 6,
                      sidePadding: horizontalPadding,
                      topPadding: 6,
                      cloud: cloud,
                    ),
                  ),
                ),
              ),
            ],
          );
          final chatColumn = NanoViewportColumn(
            body: chatBody,
            footer: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: _buildComposerBar(
                  context,
                  state,
                  notifier,
                  colors,
                  compact: compact,
                ),
              ),
            ),
          );
          if (!isDesktopWidth) {
            return Stack(
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: showMobileTerminal,
                  child: ExcludeFocus(
                    excluding: showMobileTerminal,
                    child: TickerMode(
                      enabled: !showMobileTerminal,
                      child: chatColumn,
                    ),
                  ),
                ),
                if (_terminalMounted)
                  Offstage(
                    offstage: !showMobileTerminal,
                    child: ExcludeFocus(
                      excluding: !showMobileTerminal,
                      child: TickerMode(
                        enabled: showMobileTerminal,
                        child: ChatDesktopTerminalPane(
                          isOverlayPane: true,
                          initialCommand: widget.initialTerminalCommand,
                          onClose: _closeTerminal,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }
          final reduced = MediaQuery.disableAnimationsOf(context);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: chatColumn),
              AnimatedSize(
                alignment: Alignment.centerRight,
                duration: reduced
                    ? Duration.zero
                    : NanoMotionDurations.emphasized,
                curve: NanoMotionCurves.emphasized,
                child: showTerminalSplit
                    ? SizedBox(
                        width: width * 0.45,
                        child: ChatDesktopTerminalPane(
                          initialCommand: widget.initialTerminalCommand,
                          onClose: _closeTerminal,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
    );
  }
}
