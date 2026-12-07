// nano_universal_drawer_overlay.dart — Capa flotante universal de navegación Liquid Glass.
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';
import '../../theme/nano_breakpoint.dart';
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
  bool? _lastKeyboardVisible;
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

  /// Los cambios de teclado descartan opciones FAB solo cuando cambia su visibilidad,
  /// evitando reconstrucciones globales por cada cuadro de animación del IME.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final kbVisible = (View.maybeOf(context)?.viewInsets.bottom ?? 0.0) > 0;
    if (_lastKeyboardVisible == kbVisible) return;
    _lastKeyboardVisible = kbVisible;
    _routeChanged();
  }

  /// Obtiene la ubicación coincidente actual desde `GoRouter` con fallback seguro.
  String _currentRoute() => nanoDrawerActivePath();

  /// Resuelve el destino activo del menú delegando en la política única de rutas.
  NanoDestination? _resolveSelected() =>
      NanoRoutePolicy.resolvePrimaryDestination(_currentRoute());

  /// Determina si la ruta ya está alojada dentro de `ScaffoldShell` (con su propio dock).
  bool _isInsideScaffoldShell(String loc) =>
      NanoRoutePolicy.isInsideScaffoldShell(loc);

  /// Verifica si la pantalla actual requiere el dock autónomo (`NanoStandaloneDockLayer`).
  bool _isStandaloneScreen() {
    final loc = _currentRoute();
    if (NanoRoutePolicy.hidesGlobalNavigationOverlay(loc) ||
        NanoRoutePolicy.hidesStandaloneDock(loc)) {
      return false;
    }
    return !_isInsideScaffoldShell(loc);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(nanoNavModeProvider, (_, _) => _backHandler.sync());
    // En modo escritorio el rail lateral reemplaza el dock/drawer móvil; evita doble barra.
    if (NanoBreakpoints.usesDesktopNavigation(
      width: MediaQuery.sizeOf(context).width,
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    )) {
      return const SizedBox.shrink();
    }
    if (NanoGlassWindowTracker.hasActiveModal) return const SizedBox.shrink();

    final loc = _currentRoute();
    if (NanoRoutePolicy.hidesGlobalNavigationOverlay(loc)) {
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
