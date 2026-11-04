part of 'nano_universal_drawer_overlay.dart';

/// Sitúa el menú en el espacio acordado con NanoDrawerContentInset (izquierda o derecha).
extension _NanoUniversalDrawerSurface on _NanoUniversalDrawerOverlayState {
  /// Ancla el menú al borde izquierdo o derecho de arriba abajo sin doble sábana;
  /// en móvil, tocar la página a su lado lo cierra.
  Widget _buildDrawerSurface(NanoNavPresentationState state) {
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = NanoDrawerLayout(
          viewport: constraints.biggest,
          media: media,
          onRight: state.drawerOnRight,
        );
        if (state.isDrawerOpen && layout.canShowMenu) {
          return _NanoDrawerMotion(
            onRight: state.drawerOnRight,
            builder: (dismiss, slide) => Stack(
              children: [
                if (layout.pushesPage)
                  Positioned.fill(
                    left: state.drawerOnRight ? 0 : layout.pageInset,
                    right: state.drawerOnRight ? layout.pageInset : 0,
                    child: ModalBarrier(
                      color: Theme.of(context).colorScheme.scrim.withValues(
                        alpha: Theme.of(context).brightness == Brightness.dark
                            ? 0.28
                            : 0.12,
                      ),
                      dismissible: true,
                      onDismiss: () => dismiss(notifier.closeDrawerMenu),
                      semanticsLabel: 'Cerrar menú de navegación',
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: layout.panelLeft,
                  width: layout.panelWidth,
                  height: layout.panelHeight,
                  child: slide(
                    NanoNavFloatingWindow(
                      selected: _resolveSelected(),
                      location: _currentRoute(),
                      onRight: state.drawerOnRight,
                      onDestinationSelected: (destination) {
                        notifier.closeDrawerMenu();
                        navigateFromNanoDrawer(destination);
                      },
                      onCloseMenu: notifier.closeDrawerMenu,
                      onDismiss: () => dismiss(notifier.closeDrawerMenu),
                      onRestoreBar: () => dismiss(notifier.convertToBottomBar),
                      onSideChange: (right) =>
                          notifier.setDrawerSide(onRight: right),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final path = nanoDrawerActivePath();
        if (isNanoDrawerInlineRoute(path) || isNanoDrawerAuthRoute(path)) {
          return const SizedBox.shrink();
        }
        return Stack(
          children: [
            Positioned(
              top: layout.buttonTop,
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
      },
    );
  }
}
