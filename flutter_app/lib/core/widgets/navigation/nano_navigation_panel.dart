// nano_navigation_panel.dart — Máquina de estados del dock inferior y gestos.
// QUÉ HACE: Coordina la navegación inferior compacta y la delegación al Drawer global.
// CÓMO FUNCIONA: Escucha nanoNavModeProvider; gestiona dock, reservas y menú FAB.

library;

import 'dart:async';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/nano_breakpoint.dart';
import '../../performance/nano_device_performance_tier.dart';
import 'nano_bottom_dock_layer.dart';
import 'desktop/nano_desktop_nav_rail.dart';
import 'desktop/nano_universal_desktop_navigation.dart';
import 'nano_destination.dart';
import 'nano_dock_geometry.dart';
import 'nano_dock_viewport.dart';
import 'nano_fab_backdrop_barrier.dart';
import 'nano_fab_menu.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_nav_constants.dart';
import 'nano_nav_dock_mode.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_owl_living_controller.dart';
import 'nano_universal_input.dart';

export 'nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
export 'nano_nav_dock_mode.dart' show NanoNavDockMode;
export 'nano_nav_mode_provider.dart'
    show NanoNavModeNotifier, NanoNavPresentationMode, nanoNavModeProvider;
export 'nano_shell_bar_scope.dart' show NanoShellBarScope;

part 'nano_floating_navigation_frame.dart';
part 'nano_navigation_panel_gestures.part.dart';
part 'nano_navigation_frame_layout.part.dart';

enum _NanoPanelMode { navigation, search }

class _NanoFloatingNavigationFrameState
    extends ConsumerState<NanoFloatingNavigationFrame> {
  _NanoPanelMode _panelMode = _NanoPanelMode.navigation;
  Timer? _idleTimer;
  bool _toolWasRunning = false;
  Offset _dragOffset = Offset.zero;
  Offset? _dragPosition;
  double _dockHeight = kNanoInitialDockHeight;

  void _reportDockHeight(double height) {
    if (!mounted || (height - _dockHeight).abs() < .5) return;
    setState(() => _dockHeight = height);
  }

  void _showNavigation({bool directSearch = false}) {
    _idleTimer?.cancel();
    setState(() {
      _panelMode = directSearch
          ? _NanoPanelMode.search
          : _NanoPanelMode.navigation;
      _dragOffset = Offset.zero;
    });
  }

  @override
  void initState() {
    super.initState();
    NanoGlassWindowTracker.activeModalsCount.addListener(_onModalStateChanged);
  }

  @override
  void dispose() {
    NanoGlassWindowTracker.activeModalsCount.removeListener(
      _onModalStateChanged,
    );
    _idleTimer?.cancel();
    super.dispose();
  }

  /// Una ruta nueva recibe sus propios controles sin abrir el teclado heredado.
  @override
  void didUpdateWidget(covariant NanoFloatingNavigationFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex == oldWidget.selectedIndex &&
        widget.slotId == oldWidget.slotId &&
        widget.writingVisible == oldWidget.writingVisible) {
      return;
    }
    _idleTimer?.cancel();
    _panelMode = _NanoPanelMode.navigation;
    _toolWasRunning = false;
  }

  void _onModalStateChanged() {
    if (mounted) setState(() {});
  }

  /// Sincroniza transiciones del modo del panel fuera de `build()` para evitar mutaciones durante el render.
  void _schedulePanelModeSync({
    required _NanoPanelMode targetMode,
    required bool toolRunning,
  }) {
    if (_panelMode == targetMode && _toolWasRunning == toolRunning) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_panelMode == targetMode && _toolWasRunning == toolRunning) return;
      if (targetMode == _NanoPanelMode.search) _idleTimer?.cancel();
      setState(() {
        _panelMode = targetMode;
        _toolWasRunning = toolRunning;
      });
    });
  }

  /// Delega la composición visual sin mover la propiedad del estado del dock.
  @override
  Widget build(BuildContext context) => _buildDockFrame(context);
}
