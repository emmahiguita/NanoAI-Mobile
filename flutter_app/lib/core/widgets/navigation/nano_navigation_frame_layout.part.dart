part of 'nano_navigation_panel.dart';

/// Presentación del dock y del contenido; el estado y los gestos viven en el frame.
extension _NanoNavigationFrameLayout on _NanoFloatingNavigationFrameState {
  /// Compone el viewport y su navegación a partir del mismo estado de entrada.
  Widget _buildDockFrame(BuildContext context) {
    final destination = NanoDestination.fromIndex(widget.selectedIndex);
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    final keyboardVisible = media.viewInsets.bottom > 0;
    final targetSlot = widget.slotId ?? destination.name;
    final navState = ref.watch(nanoNavModeProvider);

    final inputConfig = ref.watch(
      nanoUniversalInputProvider.select(
        (_) =>
            ref.read(nanoUniversalInputProvider.notifier).slotFor(targetSlot),
      ),
    );

    final toolRunning =
        inputConfig.toolContext != null && inputConfig.isGenerating;
    if (_toolWasRunning &&
        !toolRunning &&
        inputConfig.toolContext != null &&
        !keyboardVisible &&
        _panelMode == _NanoPanelMode.search) {
      _panelMode = _NanoPanelMode.navigation;
    }
    _toolWasRunning = toolRunning;

    if (inputConfig.keepDockVisible && _panelMode != _NanoPanelMode.search) {
      _idleTimer?.cancel();
      _panelMode = _NanoPanelMode.search;
    }

    final hasSearchBar =
        _panelMode == _NanoPanelMode.search || inputConfig.toolControls != null;
    final isBottomBar = navState.isBottomBarMode;
    final baseReserve = !isBottomBar
        ? 0.0
        : (hasSearchBar
              ? (landscape
                    ? kNanoBarScrollReserveLandscape
                    : kNanoBarScrollReserve)
              : 62.0);
    final hasModal = NanoGlassWindowTracker.hasActiveModal;
    final measuredReserve = (!isBottomBar || hasModal)
        ? 0.0
        : (_dockHeight + 20.0);
    // Reserva de scroll activa para evitar que el contenido inferior quede tapado por el dock
    final reserve = (!isBottomBar || hasModal)
        ? 0.0
        : ((measuredReserve > baseReserve ? measuredReserve : baseReserve) +
              (landscape ? kNanoDockGapLandscape : kNanoDockGapPortrait) +
              14.0);

    // Las listas protegidas y el teclado reservan espacio físico al compositor.
    final inFlow = (!isBottomBar || keyboardVisible) && !widget.fullBleed;
    final minimized = _panelMode == _NanoPanelMode.minimized;
    final searchExpanded =
        _panelMode == _NanoPanelMode.search && !navState.isFabMenuOpen;
    // El menú lateral y el dock son presentaciones excluyentes.
    final dockVisible = !hasModal && isBottomBar;
    final dock = dockVisible
        ? NanoBottomDockLayer(
            inFlow: inFlow,
            onHeight: _reportDockHeight,
            navigationVisible: navState.isBottomBarMode,
            keyboardVisible: keyboardVisible,
            landscape: landscape,
            media: media,
            minimized: minimized,
            searchExpanded: searchExpanded,
            dragOffset: _dragOffset,
            destination: destination,
            inputConfig: inputConfig,
            transparent: widget.transparentDock,
            searchHint: widget.searchHint,
            onSearch: widget.onSearch,
            onVoice: widget.onVoice,
            onOpenInput: () => _showNavigation(directSearch: true),
            onShowNavigation: () => _showNavigation(),
            onConvertToDrawer: () =>
                ref.read(nanoNavModeProvider.notifier).convertToDrawer(),
            onToggleSearch: _toggleSearch,
            onPointerDown: () => _idleTimer?.cancel(),
            onDragStart: _startHorizontalDrag,
            onDragUpdate: _updateHorizontalDrag,
            onDragEnd: _finishHorizontalDrag,
            onDragCancel: _cancelHorizontalDrag,
            onDestinationSelected: (next) =>
                widget.onDestinationSelected(next.index),
          )
        : null;
    final barrier = navState.isFabMenuOpen && !keyboardVisible && !hasModal
        ? Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  ref.read(nanoNavModeProvider.notifier).closeFabMenu(),
              // El desenfoque cubre el contenido y deja las opciones al aire.
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.58),
                  ),
                ),
              ),
            ),
          )
        : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        NanoDockViewport(
          protectTop: widget.protectTop,
          fullBleed: widget.fullBleed,
          keyboardInset: media.viewInsets.bottom,
          reserve: inFlow ? 0 : reserve,
          dock: inFlow ? dock : null,
          child: widget.child,
        ),
        if (barrier != null) barrier,
        if (!inFlow && dock != null) dock,
      ],
    );
  }
}
