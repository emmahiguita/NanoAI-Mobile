part of 'nano_universal_drawer_overlay.dart';

/// Ciclo de vida del overlay global: ruta, teclado, modales y prioridad de Atrás.
extension _NanoUniversalDrawerLifecycle on _NanoUniversalDrawerOverlayState {
  /// Registra cada listener una sola vez y captura la ruta canónica inicial.
  void _initNavigationLifecycle() {
    _previousLocation = nanoDrawerActivePath();
    _backHandler = NanoNavigationBackHandler(
      readState: () => ref.read(nanoNavModeProvider),
      notifier: () => ref.read(nanoNavModeProvider.notifier),
    );
    WidgetsBinding.instance.addObserver(this);
    AppRouter.router.routerDelegate.addListener(_routeChanged);
    NanoGlassWindowTracker.activeModalsCount.addListener(_routeChanged);
    _routeChanged();
  }

  /// Consolida notificaciones fuera del build para no modificar Riverpod durante layout.
  void _routeChanged() {
    if (!mounted || _syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      final location = nanoDrawerActivePath();
      final kbVisible = (View.maybeOf(context)?.viewInsets.bottom ?? 0.0) > 0;
      _lastKeyboardVisible = kbVisible;
      final notifier = ref.read(nanoNavModeProvider.notifier);
      if (_previousLocation != location) {
        _previousLocation = location;
        notifier.closeTransientMenus();
      } else if (NanoGlassWindowTracker.hasActiveModal || kbVisible) {
        notifier.closeFabMenu();
      }
      _backHandler.sync();
      setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Libera observadores y back handler antes de invalidar el WidgetRef del estado.
  void _disposeNavigationLifecycle() {
    WidgetsBinding.instance.removeObserver(this);
    AppRouter.router.routerDelegate.removeListener(_routeChanged);
    NanoGlassWindowTracker.activeModalsCount.removeListener(_routeChanged);
    _backHandler.dispose();
  }
}
