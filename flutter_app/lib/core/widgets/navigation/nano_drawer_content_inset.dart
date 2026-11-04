import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_drawer_layout.dart';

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

/// Inicio integra el acceso al menú al lado de Nano AI sin barra superior adicional.
bool isNanoDrawerInlineRoute(String path) =>
    path == '/dashboard' || path == '/automation' || path == '/settings';

/// Reserva universal para el control del drawer sin superponerlo a las cabeceras.
class NanoDrawerContentInset extends ConsumerWidget {
  const NanoDrawerContentInset({super.key, required this.child});
  final Widget child;

  /// Reserva el lado izquierdo o derecho con una única superficie continua. En móvil
  /// desplaza la página con su ancho habitual. El menú FAB no afecta esta reserva.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
      ]),
      child: child,
      builder: (context, content) {
        final path = nanoDrawerActivePath();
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
            final top = hasRail && !showMenu && !isNanoDrawerInlineRoute(path)
                ? layout.headerHeight
                : 0.0;
            final side = showMenu ? layout.pageInset : 0.0;
            final leftSide = showMenu && !onRight ? side : 0.0;
            final rightSide = showMenu && onRight ? side : 0.0;
            final push = showMenu && layout.pushesPage;
            final pageWidth = push ? viewport.width : viewport.width - side;
            final scheme = Theme.of(context).colorScheme;
            return ColoredBox(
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
                      child: ExcludeFocus(
                        excluding: push,
                        child: ExcludeSemantics(
                          excluding: push,
                          child: content!,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
