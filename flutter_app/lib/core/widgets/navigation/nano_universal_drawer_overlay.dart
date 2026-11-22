// nano_universal_drawer_overlay.dart — Capa flotante universal de navegación Liquid Glass.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_destination.dart';
import 'nano_drawer_router.dart';
import 'nano_nav_floating_window.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_standalone_dock_layer.dart';
import 'nano_navigation_back_handler.dart';
import 'nano_drawer_drop_button.dart';
import 'nano_drawer_layout.dart';
import 'nano_drawer_content_inset.dart';
import 'nano_contextual_drawer_registry.dart';
export 'nano_drawer_content_inset.dart';

part 'nano_universal_drawer_lifecycle.dart';
part 'nano_universal_drawer_surface.dart';

/// Overlay global que coordina el drawer flotante y el dock en pantallas autónomas.
///
/// 1. Qué hace: Supervisa la ruta activa de `AppRouter` y el contador de modales activos
///    para mostrar la ventana flotante del drawer o el dock standalone cuando corresponde.
/// 2. Para qué sirve: Evita barras duplicadas en rutas hijas de `ScaffoldShell` y oculta
///    la navegación flotante en pantallas de autenticación (`/auth/*`) o sobre diálogos.
/// 3. Cómo funciona: Suscribe listeners a `routerDelegate` y `NanoGlassWindowTracker` en
///    `initState` y los libera estrictamente en `dispose`.
/// 4. Entradas y salidas: No recibe argumentos; lee estado de [nanoNavModeProvider].
/// 5. Dependencias: [AppRouter], [NanoGlassWindowTracker], [NanoNavFloatingWindow],
///    [NanoStandaloneDockLayer].
/// 6. Estado modificado: Reconstruye la vista cuando cambia la ruta o el conteo de modales.
/// 7. Errores controlados: Captura excepciones al leer `currentConfiguration` devolviendo `/dashboard`.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (orquestador global de navegación).
class NanoUniversalDrawerOverlay extends ConsumerStatefulWidget {
  const NanoUniversalDrawerOverlay({
    super.key,
    required this.layout,
    required this.drawerVisible,
    required this.hasInlineHeader,
  });

  final NanoDrawerLayout layout;
  final bool drawerVisible;
  final bool hasInlineHeader;
  @override
  ConsumerState<NanoUniversalDrawerOverlay> createState() =>
      _NanoUniversalDrawerOverlayState();
}

class _NanoUniversalDrawerOverlayState
    extends ConsumerState<NanoUniversalDrawerOverlay>
    with WidgetsBindingObserver {
  late final NanoNavigationBackHandler _backHandler;
  late String _previousLocation;
  bool _syncScheduled = false;
  @override
  void initState() {
    super.initState();
    _initNavigationLifecycle();
    NanoContextualDrawerRegistry.instance.addListener(_routeChanged);
  }

  @override
  void dispose() {
    NanoContextualDrawerRegistry.instance.removeListener(_routeChanged);
    _disposeNavigationLifecycle();
    super.dispose();
  }

  /// Los cambios de teclado descartan opciones FAB que ya no serían visibles.
  @override
  void didChangeMetrics() => _routeChanged();

  /// Obtiene la ubicación coincidente actual desde `GoRouter` con fallback seguro.
  String _currentRoute() => nanoDrawerActivePath();

  /// Resuelve el destino activo del menú a partir del prefijo de la ruta actual.
  /// Si la ruta es una subpantalla (/chat, /browser), devuelve null para evitar selecciones zombi.
  NanoDestination? _resolveSelected() => switch (_currentRoute()) {
    final loc
        when loc.startsWith('/dashboard') || loc.startsWith('/automation') =>
      NanoDestination.automation,
    final loc when loc.startsWith('/models') => NanoDestination.models,
    final loc when loc.startsWith('/terminal') => NanoDestination.terminal,
    final loc when loc.startsWith('/database') => NanoDestination.terminal,
    final loc when loc.startsWith('/settings') => NanoDestination.settings,
    _ => null,
  };

  /// Identifica rutas de sesión y autenticación (`/session-gate`, `/auth/*`) donde no debe
  /// mostrarse ninguna barra o botón de navegación.
  bool _isAuthScreen(String loc) => isNanoDrawerAuthRoute(loc);

  /// Determina si la ruta ya está alojada dentro de `ScaffoldShell` (que posee su propio dock).
  bool _isInsideScaffoldShell(String loc) {
    if (loc == '/dashboard' || loc == '/automation' || loc == '/store') {
      return true;
    }
    return const [
      '/models',
      '/terminal',
      '/database',
      '/settings',
      '/browser',
    ].any(loc.startsWith);
  }

  /// Verifica si la pantalla actual requiere el dock autónomo (`NanoStandaloneDockLayer`).
  bool _isStandaloneScreen() {
    final loc = _currentRoute();
    if (_isAuthScreen(loc)) return false;
    return !_isInsideScaffoldShell(loc);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(nanoNavModeProvider, (_, _) => _backHandler.sync());
    if (NanoGlassWindowTracker.hasActiveModal) return const SizedBox.shrink();

    final loc = _currentRoute();
    if (_isAuthScreen(loc) || loc.startsWith('/chat')) {
      return const SizedBox.shrink();
    }

    final navState = ref.watch(nanoNavModeProvider);
    if (navState.isDrawerMode || widget.drawerVisible) {
      return _buildDrawerSurface(navState, widget.layout, widget.drawerVisible);
    }

    if (!_isStandaloneScreen()) return const SizedBox.shrink();

    return NanoStandaloneDockLayer(selected: _resolveSelected());
  }
}
