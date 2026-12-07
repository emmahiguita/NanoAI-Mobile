import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';
import '../../theme/nano_motion.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_drawer_layout.dart';
import 'nano_drawer_header_scope.dart';

part 'nano_drawer_motion.part.dart';
part 'nano_drawer_viewport.part.dart';

/// Lee la coincidencia superior, incluso cuando la ruta se abrió con push.
String nanoDrawerActivePath() => NanoRoutePolicy.activePath(AppRouter.router);

/// Política compartida: las rutas de autenticación no alojan navegación de Nano.
bool isNanoDrawerAuthRoute(String path) => NanoRoutePolicy.isAuthRoute(path);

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
        final allowsDrawer =
            !NanoRoutePolicy.hidesGlobalNavigationOverlay(path) &&
            !NanoGlassWindowTracker.hasActiveModal;
        final hasRail = drawerMode && allowsDrawer;
        final menuOpen = hasRail && drawerOpen;
        return LayoutBuilder(
          builder: (context, constraints) {
            // Lee solo padding (y viewInsets únicamente con rail activo) para
            // no reconstruir todo el árbol raíz en cada cuadro del teclado.
            final padding = MediaQuery.paddingOf(context);
            final viewInsetsBottom = hasRail
                ? MediaQuery.viewInsetsOf(context).bottom
                : 0.0;
            final viewport = constraints.biggest;
            final layout = NanoDrawerLayout(
              viewport: viewport,
              padding: padding,
              viewInsetsBottom: viewInsetsBottom,
              onRight: onRight,
            );
            final canShowMenu = allowsDrawer && layout.canShowMenu;
            return _NanoDrawerMotion(
              open: menuOpen && canShowMenu,
              available: canShowMenu,
              onRight: onRight,
              builder: (progress, side, showMenu) => _buildDrawerViewport(
                layout: layout,
                viewInsetsBottom: viewInsetsBottom,
                progress: progress,
                side: side,
                isDrawerOpen: menuOpen && canShowMenu,
                showMenu: showMenu,
                hasRail: hasRail,
                hasInlineHeader: hasInlineHeader,
                content: content!,
              ),
            );
          },
        );
      },
    );
  }
}
