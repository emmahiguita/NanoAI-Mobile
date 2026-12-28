part of 'terminal_screen.dart';

/// Editor y salida comparten dueño; el teclado descuenta espacio una sola vez.
extension _TerminalLayout on _TerminalTabScreenState {
  NanoTerminalState? get _activeTerminalState => _sessions.isEmpty
      ? null
      : _sessions[_active].key.currentState as NanoTerminalState?;

  /// El viewport compartido ya descuenta el teclado y publica la reserva
  /// del dock. Inyecta `runtimeEngineProvider.notifier.client` (`RoutedLlmEngineClient`)
  /// para que `ai` e `infer` consulten el motor local/remoto activo sin duplicar RAM.
  Widget _buildTerminalLayout(BuildContext context) {
    // Escucha cambios de cuenta Google sin ejecutar I/O en cada frame de build().
    ref.listen(googleAccountProvider, (prev, next) {
      if (next.isConnected &&
          next.email.trim().isNotEmpty &&
          (prev?.email != next.email || prev?.isConnected != next.isConnected)) {
        AgySessionHelper.syncGoogleAccountSession(
          email: next.email,
          displayName: next.displayName,
        );
      }
    });
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [colors.backgroundPrimary, colors.backgroundSecondary],
              ),
            ),
          ),
        ),
        Positioned(
          top: -80,
          right: -40,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  colors.accentSky.withValues(alpha: isDark ? 0.12 : 0.07),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Modo compacto/horizontal: prioriza filas útiles de consola sobre chrome vertical.
              final compact = constraints.maxHeight < 420;
              final hideTabs = constraints.maxHeight < 160;
              final bottomReserve = MediaQuery.paddingOf(context).bottom;
              final toolDispatcher = ref.watch(agentDispatcherProvider);
              final routedEngine = ref
                  .watch(runtimeEngineProvider.notifier)
                  .client;
              final chatState = ref.watch(chatProvider);
              final box = TerminalViewBox(
                sessions: _sessions,
                activeIndex: _active,
                engine: routedEngine,
                ensureEngineReady: () {
                  final selected = ref.read(chatProvider);
                  return ref
                      .read(runtimeEngineProvider.notifier)
                      .ensureReady(modelPath: selected.activeModelPath);
                },
                engineModelLabel: chatState.activeModel,
                commandFocusNode: _commandFocusNode,
                commandController: _commandController,
                initialCommand: widget.initialCommand,
                initialSessionId: _initialSessionId,
                directInput: _directInput,
                toolDispatcher: toolDispatcher,
                ensureMcpReady: () => ref
                    .read(mcpConnectionRegistryProvider)
                    .ensureToolsDiscovered(),
                skillContextSource: (query) =>
                    ref.read(promptSkillStoreProvider).contextFor(query),
                onTitleChanged: _renameSession,
                onActivePtyChanged: (ptyOn) {
                  if (mounted && _activePty != ptyOn) {
                    _update(() => _activePty = ptyOn);
                  }
                },
              );
              final activeHasPty = _activeTerminalState?.isPtyActive ?? _activePty;
              return Column(
                children: [
                  if (!hideTabs)
                    TerminalTopBar(
                      sessions: _sessions,
                      activeIndex: _active,
                      compact: compact || widget.embedded,
                      embedded: widget.embedded,
                      onEmbeddedBack: widget.onEmbeddedBack,
                      extraTrailing: widget.embeddedTrailing,
                      onSelectTab: (index) => _update(() {
                        _active = index;
                        _activePty =
                            (_sessions[index].key.currentState as NanoTerminalState?)
                                ?.isPtyActive ??
                            false;
                      }),
                      onCloseTab: _closeTab,
                      onAddTab: _addNewTab,
                      onOpenAgyControl: () =>
                          _activeTerminalState?.openAgyControlPanel(),
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, area) {
                        final square = _isSquareMode && !compact;
                        final side = area.biggest.shortestSide;
                        return Center(
                          child: SizedBox(
                            width: square ? side : area.maxWidth,
                            height: square ? side : area.maxHeight,
                            child: box,
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: bottomReserve),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * (hideTabs ? 1 : .5),
                      ),
                      child: SingleChildScrollView(
                        reverse: true,
                        child: TerminalCommandBar(
                          controller: _commandController,
                          focusNode: _commandFocusNode,
                          compact: compact,
                          hideAccessories: activeHasPty,
                          onSubmit: _submitTerminalCommand,
                          onHistoryPrev: _navigateHistoryPrev,
                          onHistoryNext: _navigateHistoryNext,
                          onDeleteChar: _deleteChar,
                          onMoveCursor: _moveCursor,
                          onInterrupt: _interruptCommand,
                          onInsertSnippet: _insertSnippet,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// OSC 0 puede llegar tras un cambio de pestañas. El ID identifica el
  /// emisor aunque su posición cambie o se haya cerrado.
  void _renameSession(int id, String title) {
    final index = _sessions.indexWhere((session) => session.id == id);
    if (index >= 0 && _sessions[index].name != title) {
      _update(() => _sessions[index].name = title);
    }
  }
}
