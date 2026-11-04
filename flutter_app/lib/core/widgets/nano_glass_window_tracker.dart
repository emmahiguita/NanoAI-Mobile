// nano_glass_window_tracker.dart
//
// QUÉ HACE:
// Rastrea reactivamente el número de ventanas modales y diálogos de cristal actualmente abiertos.
//
// CÓMO FUNCIONA:
// - Registra rutas modales (PopupRoute, DialogRoute, ModalBottomSheetRoute) mediante [NanoModalRouteObserver].
// - Expone [activeModalsCount] como [ValueNotifier<int>].
// - [notifyOpened] y [notifyClosed] permiten registro manual complementario.
//
// POR QUÉ:
// Permite que la capa universal de navegación [NanoUniversalDrawerOverlay] y [NanoNavigationPanel]
// oculten el dock y prevengan cualquier solapamiento visual con modales y hojas flotantes (< 80 líneas).

import 'package:flutter/material.dart';

/// Página opaca con navegación propia. El dock vuelve al salir de la ruta.
class NanoNavigationCoverPageRoute<T> extends MaterialPageRoute<T> {
  NanoNavigationCoverPageRoute({required super.builder, super.settings});
}

/// Coordinador reactivo de modales activos en la aplicación.
abstract final class NanoGlassWindowTracker {
  /// Contador observable de ventanas modales visibles en pantalla.
  static final ValueNotifier<int> activeModalsCount = ValueNotifier<int>(0);

  static final Set<Route<dynamic>> _activeModalRoutes = <Route<dynamic>>{};
  static int _manualModalsCount = 0;

  /// Registra un modal o una página que cubre el dock universal.
  static void registerRoute(Route<dynamic> route) {
    if (route is NanoNavigationCoverPageRoute ||
        route is PopupRoute ||
        (route is ModalRoute && !route.isFirst && !route.opaque)) {
      if (_activeModalRoutes.add(route)) {
        _sync();
      }
    }
  }

  /// Desregistra una ruta modal que ha sido cerrada o descartada.
  static void unregisterRoute(Route<dynamic> route) {
    if (_activeModalRoutes.remove(route)) {
      _sync();
    }
  }

  /// Registra la apertura manual de una nueva ventana modal o diálogo.
  static void notifyOpened() {
    _manualModalsCount++;
    _sync();
  }

  /// Registra el cierre manual de una ventana modal activa.
  static void notifyClosed() {
    if (_manualModalsCount > 0) {
      _manualModalsCount--;
      _sync();
    }
  }

  static void _sync() {
    activeModalsCount.value = _activeModalRoutes.length + _manualModalsCount;
  }

  /// Indica si actualmente existe al menos un diálogo o modal visible.
  static bool get hasActiveModal => activeModalsCount.value > 0;
}

/// Observador global de navegación para registrar la apertura y cierre automático
/// de cualquier ruta modal (Dialog, BottomSheet, Popup) en el Navigator de la aplicación.
class NanoModalRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    NanoGlassWindowTracker.registerRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    NanoGlassWindowTracker.unregisterRoute(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    NanoGlassWindowTracker.unregisterRoute(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) NanoGlassWindowTracker.unregisterRoute(oldRoute);
    if (newRoute != null) NanoGlassWindowTracker.registerRoute(newRoute);
  }
}
