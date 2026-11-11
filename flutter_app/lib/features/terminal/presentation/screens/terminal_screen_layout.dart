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
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 500;
            final hideTabs = constraints.maxHeight < 160;
            final toolDispatcher = ref.watch(agentDispatcherProvider);
            final routedEngine = ref.watch(runtimeEngineProvider.notifier).client;
            final box = TerminalViewBox(
              sessions: _sessions,
              activeIndex: _active,
              engine: routedEngine,
              commandFocusNode: _commandFocusNode,
              commandController: _commandController,
              initialCommand: widget.initialCommand,
              initialSessionId: _initialSessionId,
              directInput: _directInput,
              toolDispatcher: toolDispatcher,
              onTitleChanged: _renameSession,
            );
            return Column(
              children: [
                if (!hideTabs)
                  TerminalTopBar(
                    sessions: _sessions,
                    activeIndex: _active,
                    isSquareMode: _isSquareMode,
                    onSelectTab: (index) => _update(() => _active = index),
                    onCloseTab: _closeTab,
                    onAddTab: _addNewTab,
                    onToggleSquare: () =>
                        _update(() => _isSquareMode = !_isSquareMode),
                    onOpenAgyPanel: () =>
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
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * (hideTabs ? 1 : .5),
                  ),
                  child: SingleChildScrollView(
                    reverse: true,
                    child: TerminalCommandBar(
                      controller: _commandController,
                      focusNode: _commandFocusNode,
                      onSubmit: _submitTerminalCommand,
                      onInstallPackages: () =>
                          showTerminalPackageDialog(context),
                      directInput: _directInput,
                      onToggleDirect: () =>
                          _update(() => _directInput = !_directInput),
                      onOpenLibrary: () =>
                          _activeTerminalState?.openCommandLibrary(),
                      onOpenAgyPanel: () =>
                          _activeTerminalState?.openAgyControlPanel(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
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

  /// Conserva bytes del comando. Si el texto está vacío en modo PTY interactivo,
  /// envía retorno de carro (Enter) para confirmar menús TUI como agy.
  void _submitTerminalCommand(String text) {
    final state = _activeTerminalState;
    if (state == null) return;
    state.executeCommand(text);
    _commandController.clear();
    _commandFocusNode.requestFocus();
  }
}
