import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_drawer_layout.dart';
import 'nano_drawer_header_scope.dart';

/// Lee la coincidencia superior, incluso cuando la ruta se abrió con push.
String nanoDrawerActivePath() {
  final configuration = AppRouter.router.routerDelegate.currentConfiguration;
  return configuration.matches.lastOrNull?.matchedLocation ??
      configuration.uri.path;
}

/// Política compartida: las rutas de autenticación no alojan navegación de Nano.
bool isNanoDrawerAuthRoute(String path) => const [
  '/session-gate',
  '/auth/',
  '/login',
  '/register',
  '/forgot-password',
  '/verify-email',
].any(path.startsWith);

/// Reserva universal para el control del drawer sin superponerlo a las cabeceras.
class NanoDrawerContentInset extends ConsumerStatefulWidget {
  const NanoDrawerContentInset({
    super.key,
    required this.child,
    required this.floatingLayer,
    required this.navigationLayer,
  });

  final Widget child;
  final Widget floatingLayer;
  final Widget Function(
    NanoDrawerLayout layout,
    bool drawerVisible,
    bool hasInlineHeader,
  )
  navigationLayer;

  @override
  ConsumerState<NanoDrawerContentInset> createState() =>
      _NanoDrawerContentInsetState();
}

class _NanoDrawerContentInsetState
    extends ConsumerState<NanoDrawerContentInset> {
  final _headers = NanoDrawerHeaderRegistry();

  /// Libera la señal que comparten el viewport y sus cabeceras.
  @override
  void dispose() {
    _headers.dispose();
    super.dispose();
  }

  /// Reserva el lado izquierdo o derecho con una única superficie continua. En móvil
  /// desplaza la página con su ancho habitual. El menú FAB no afecta esta reserva.
  @override
  Widget build(BuildContext context) {
    final (drawerMode, drawerOpen, onRight) = ref.watch(
      nanoNavModeProvider.select(
        (state) =>
            (state.isDrawerMode, state.isDrawerOpen, state.drawerOnRight),
      ),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppRouter.router.routerDelegate,
        NanoGlassWindowTracker.activeModalsCount,
        _headers,
      ]),
      child: widget.child,
      builder: (context, content) {
        final path = nanoDrawerActivePath();
        final hasInlineHeader = _headers.hasVisibleHeader;
        final hasRail =
            drawerMode &&
            !isNanoDrawerAuthRoute(path) &&
            !NanoGlassWindowTracker.hasActiveModal;
        final menuOpen = hasRail && drawerOpen;
        return LayoutBuilder(
          builder: (context, constraints) {
            final media = MediaQuery.of(context);
            final viewport = constraints.biggest;
            final layout = NanoDrawerLayout(
              viewport: viewport,
              media: media,
              onRight: onRight,
            );
            final showMenu = menuOpen && layout.canShowMenu;
            // La cabecera solo ocupa espacio mientras el acceso superior está visible.
            final top = hasRail && !showMenu && !hasInlineHeader
                ? layout.headerHeight
                : 0.0;
            final side = showMenu ? layout.pageInset : 0.0;
            final leftSide = showMenu && !onRight ? side : 0.0;
            final rightSide = showMenu && onRight ? side : 0.0;
            final push = showMenu && layout.pushesPage;
            final pageWidth = push ? viewport.width : viewport.width - side;
            final scheme = Theme.of(context).colorScheme;
            final page = ColoredBox(
              color: showMenu
                  ? scheme.surfaceContainerLow
                  : (hasRail ? scheme.surface : Colors.transparent),
              child: Padding(
                padding: EdgeInsets.only(
                  top: top,
                  left: leftSide,
                  right: rightSide,
                ),
                child: MediaQuery(
                  data: media.copyWith(
                    size: Size(pageWidth, viewport.height - top),
                    padding: media.padding.copyWith(
                      top: top > 0 ? 0 : null,
                      left: leftSide > 0 ? 0 : null,
                      right: rightSide > 0 ? 0 : null,
                    ),
                    viewPadding: media.viewPadding.copyWith(
                      top: top > 0 ? 0 : null,
                      left: leftSide > 0 ? 0 : null,
                      right: rightSide > 0 ? 0 : null,
                    ),
                  ),
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: onRight
                          ? Alignment.topRight
                          : Alignment.topLeft,
                      minWidth: pageWidth,
                      maxWidth: pageWidth,
                      child: IgnorePointer(
                        ignoring: push,
                        child: ExcludeFocus(
                          excluding: push,
                          child: ExcludeSemantics(
                            excluding: push,
                            child: NanoDrawerHeaderScope(
                              registry: _headers,
                              inlineEnabled: hasInlineHeader,
                              child: content!,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            // La pagina y el panel consumen la misma medida en el mismo frame.
            return Stack(
              fit: StackFit.expand,
              children: [
                page,
                Offstage(
                  offstage: showMenu,
                  child: ExcludeFocus(
                    excluding: showMenu,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [widget.floatingLayer],
                    ),
                  ),
                ),
                widget.navigationLayer(layout, showMenu, hasInlineHeader),
              ],
            );
          },
        );
      },
    );
  }
}
