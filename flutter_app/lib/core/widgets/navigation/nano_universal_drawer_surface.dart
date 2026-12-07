part of 'nano_universal_drawer_overlay.dart';

/// Usa el mismo progreso para el panel y su telón, también durante Atrás.
extension _NanoUniversalDrawerSurface on _NanoUniversalDrawerOverlayState {
  /// Ancla el panel al lado activo y usa un acceso inferior en rutas sin cabecera.
  Widget _buildDrawerSurface(
    NanoNavPresentationState state,
    NanoDrawerLayout layout,
    bool drawerVisible,
  ) {
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final contextualEntry = NanoContextualDrawerRegistry.instance.entryFor(
      _currentRoute(),
    );
    final viewportWidth = layout.viewportWidth > 0
        ? layout.viewportWidth
        : MediaQuery.sizeOf(context).width;
    final panelWidth = contextualEntry == null
        ? layout.panelWidth
        : (viewportWidth * .92).clamp(layout.panelWidth, 360.0).toDouble();
    if (drawerVisible) {
      final progress = NanoDrawerMotionScope.progressOf(context);
      final side = NanoDrawerMotionScope.sideOf(
        context,
        onRight: state.drawerOnRight,
      );
      final theme = Theme.of(context);
      final scrimAlpha = theme.brightness == Brightness.dark ? .22 : .10;
      return Stack(
        children: [
          Positioned.fill(
            // En iOS sobre WKWebView (UiKitView), animar directamente el alpha en ColoredBox
            // evita el OpacityLayer/ModalBarrier que deja velos opacos sobre WhatsApp Web.
            child: IgnorePointer(
              ignoring: !state.isDrawerOpen,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: state.isDrawerOpen ? notifier.closeDrawerMenu : null,
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (_, _) => ColoredBox(
                    color: theme.colorScheme.scrim.withValues(
                      alpha: scrimAlpha * progress.value.clamp(0.0, 1.0),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            width: panelWidth,
            height: layout.panelHeight,
            child: AnimatedBuilder(
              animation: Listenable.merge([progress, side]),
              child: IgnorePointer(
                ignoring: !state.isDrawerOpen,
                child: ExcludeFocus(
                  excluding: !state.isDrawerOpen,
                  child: ExcludeSemantics(
                    excluding: !state.isDrawerOpen,
                    // RepaintBoundary aísla la textura del panel para componer
                    // posición y deslizamiento 100 % en GPU sin pase de layout.
                    child: RepaintBoundary(
                      child: NanoNavFloatingWindow(
                        selected: _resolveSelected(),
                        location: _currentRoute(),
                        onRight: state.drawerOnRight,
                        onDestinationSelected: (destination) {
                          notifier.closeDrawerMenu();
                          navigateFromNanoDrawer(destination);
                        },
                        onCloseMenu: notifier.closeDrawerMenu,
                        onDismiss: notifier.closeDrawerMenu,
                        onRestoreBar: notifier.convertToBottomBar,
                        onSideChange: (right) =>
                            notifier.setDrawerSide(onRight: right),
                        contextualContent: contextualEntry?.builder(
                          context,
                          notifier.closeDrawerMenu,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              builder: (context, child) {
                final s = side.value.clamp(0.0, 1.0);
                final p = progress.value.clamp(0.0, 1.0);
                final sideX = (viewportWidth - panelWidth) * s;
                final slideX = (2 * s - 1) * (1 - p) * panelWidth;
                return Transform.translate(
                  offset: Offset(sideX + slideX, 0),
                  child: child,
                );
              },
            ),
          ),
        ],
      );
    }
    final path = nanoDrawerActivePath();
    final media = MediaQuery.of(context);
    if (widget.hasInlineHeader ||
        isNanoDrawerAuthRoute(path) ||
        media.viewInsets.bottom > 0) {
      return const SizedBox.shrink();
    }
    return Stack(
      children: [
        Positioned(
          bottom: media.padding.bottom + NanoDrawerLayout.gap,
          left: state.drawerOnRight ? null : layout.buttonLeft,
          right: state.drawerOnRight ? layout.buttonRight : null,
          child: NanoDrawerDropButton(
            onOpen: notifier.toggleDrawerMenu,
            onRestoreBar: notifier.convertToBottomBar,
            onSideChange: (right) => notifier.setDrawerSide(onRight: right),
          ),
        ),
      ],
    );
  }
}
