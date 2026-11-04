import 'package:flutter/widgets.dart';
import '../../router/app_router.dart';
import '../nano_glass_window_tracker.dart';
import 'nano_nav_mode_provider.dart';

/// Intercepta Atrás para menús globales que viven fuera del Navigator de las rutas.
class NanoNavigationBackHandler {
  NanoNavigationBackHandler({required this.readState, required this.notifier}) {
    _dispatcher = AppRouter.router.backButtonDispatcher
        .createChildBackButtonDispatcher();
    _dispatcher.addCallback(_handleBack);
  }
  final NanoNavPresentationState Function() readState;
  final NanoNavModeNotifier Function() notifier;
  late final ChildBackButtonDispatcher _dispatcher;

  /// Reclama prioridad solo con un menú abierto; conserva el back normal del router.
  void sync() {
    final state = readState();
    if (state.isDrawerOpen || state.isFabMenuOpen) {
      _dispatcher.takePriority();
    } else {
      _dispatcher.parent.forget(_dispatcher);
    }
  }

  /// Los diálogos superiores conservan prioridad; el menú se cierra antes de navegar.
  Future<bool> _handleBack() async {
    if (NanoGlassWindowTracker.hasActiveModal) return false;
    final state = readState();
    if (state.isFabMenuOpen) {
      notifier().closeFabMenu();
      return true;
    }
    if (state.isDrawerOpen) {
      notifier().closeDrawerMenu();
      return true;
    }
    return false;
  }

  /// Retira callback y prioridad sin dejar al router dependiente de un overlay muerto.
  void dispose() {
    _dispatcher.parent.forget(_dispatcher);
    _dispatcher.removeCallback(_handleBack);
  }
}
