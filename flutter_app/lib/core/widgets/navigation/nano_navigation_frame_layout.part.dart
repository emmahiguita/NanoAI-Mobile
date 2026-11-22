part of 'nano_navigation_panel.dart';

/// Presentación del dock y del contenido; el estado y los gestos viven en el frame.
extension _NanoNavigationFrameLayout on _NanoFloatingNavigationFrameState {
  /// Compone el viewport y su navegación a partir del mismo estado de entrada.
  Widget _buildDockFrame(BuildContext context) {
    final destination = NanoDestination.maybeFromIndex(widget.selectedIndex);
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    final keyboardVisible = media.viewInsets.bottom > 0;
    final targetSlot = widget.slotId ?? destination?.name ?? 'browser';
    final navState = ref.watch(nanoNavModeProvider);

    // Capturar el notifier antes de .select() evita invocar ref.read() sobre un
    // ConsumerStatefulElement ya desmontado durante transiciones de ruta.
    final inputNotifier = widget.writingVisible
        ? ref.read(nanoUniversalInputProvider.notifier)
        : null;
    final inputConfig = inputNotifier != null
        ? ref.watch(
            nanoUniversalInputProvider.select(
              (_) => inputNotifier.slotFor(targetSlot),
            ),
          )
        : const NanoUniversalInputConfig();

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
              : (landscape ? 80.0 : 96.0));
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

    // El teclado y los controles fijos reducen el viewport sin mover el editor.
    final reserveDockSpace =
        !widget.fullBleed && (keyboardVisible || widget.reserveDockSpace);
    final minimized = _panelMode == _NanoPanelMode.minimized;
    final searchExpanded =
        widget.writingVisible &&
        _panelMode == _NanoPanelMode.search &&
        !navState.isFabMenuOpen;
    // Sincroniza estado de escucha, generación y búsqueda solo cuando cambia realmente,
    // evitando agendar callbacks post-frame redundantes en cada build del shell.
    final currentSnap = ref.read(nanoOwlLivingProvider);
    if (currentSnap.isListening != inputConfig.isListening ||
        currentSnap.isProcessing != inputConfig.isGenerating ||
        currentSnap.isSearchExpanded != searchExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(nanoOwlLivingProvider.notifier).syncAppContext(
          isListening: inputConfig.isListening,
          isProcessing: inputConfig.isGenerating,
          searchExpanded: searchExpanded,
        );
      });
    }
    // El menú lateral y el dock son presentaciones excluyentes.
    final dockVisible = !hasModal && isBottomBar;
    final dock = dockVisible
        ? NanoBottomDockLayer(
            onHeight: _reportDockHeight,
            navigationVisible: navState.isBottomBarMode,
            writingVisible: widget.writingVisible,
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
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: NanoMotion.adapt(context, NanoMotionDurations.emphasized),
            curve: NanoMotionCurves.standardDecel,
            builder: (_, value, child) => Opacity(opacity: value, child: child),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ref.read(nanoNavModeProvider.notifier).closeFabMenu(),
              // Evita BackdropFilter a pantalla completa sobre WebViews en Android ≤ 8.5 GB.
              child: NanoDevicePerformanceTier.instance.allowDockBackdropBlur
                  ? ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.22),
                        ),
                      ),
                    )
                  : ColoredBox(color: Colors.black.withValues(alpha: 0.30)),
            ),
          )
        : null;
    return NanoDockViewport(
      protectTop: widget.protectTop,
      fullBleed: widget.fullBleed,
      reserveDockSpace: reserveDockSpace,
      scrollReserve: reserve,
      barrier: barrier,
      dock: dock,
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          // En Android ≤ 8 GB evita disparar animaciones del shader/búho en el dock
          // mientras el usuario desplaza listas para reservar el 100 % del presupuesto al scroll.
          if (dockVisible &&
              NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop &&
              !MediaQuery.disableAnimationsOf(context)) {
            final delta = n.scrollDelta ?? 0.0;
            final vertical = n.metrics.axis == Axis.vertical;
            ref.read(nanoOwlLivingProvider.notifier).reportScrollDelta(
              vertical ? delta : 0.0,
              vertical ? 0.0 : delta,
            );
          }
          return false;
        },
        child: widget.child,
      ),
    );
  }
}
