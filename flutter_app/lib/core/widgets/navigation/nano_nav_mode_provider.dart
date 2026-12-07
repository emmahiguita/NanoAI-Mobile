// nano_nav_mode_provider.dart — Inyección de estado para la navegación interactiva.
// QUÉ HACE: Gestiona si la interfaz presenta Barra Inferior, Píldora Minimizada, Drawer o Menú FAB.
// CÓMO FUNCIONA: Métodos explícitos para alternar drawer, lado izquierdo/derecho, barra y menú FAB.
// POR QUÉ: Satisface DIP/SRP y preserva el estado global de navegación en todas las rutas (< 175 líneas).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

import 'nano_nav_mode_persistence.dart';
import 'nano_nav_mode_state.dart';

export 'nano_nav_mode_state.dart';

/// Notificador de estado inyectado para la navegación adaptativa.
///
/// 1. Qué hace: Administra el modo de navegación (Barra Inferior, Drawer, Menú FAB).
/// 2. Para qué sirve: Mantiene la barra aprobada o el drawer sin dañar sus funcionalidades.
/// 3. Cómo funciona: Alterna estados inmutables con métodos claros y sin acoplamientos.
/// 4. Entradas y salidas: Métodos de conversión, apertura y cierre de menús.
/// 5. Dependencias: `flutter_riverpod`.
/// 6. Estado modificado: [NanoNavPresentationState].
/// 7. Errores controlados: Evita estados nulos y garantiza consistencia en hot reload.
/// 8. Responsabilidad arquitectónica: Core/Navigation (fuente de verdad de presentación).
class NanoNavModeNotifier extends StateNotifier<NanoNavPresentationState> {
  NanoNavModeNotifier() : super(const NanoNavPresentationState()) {
    unawaited(_hydratePreferences());
  }

  bool _userMutated = false;

  /// Restaura el modo y lado elegidos previamente sin sobrescribir cambios manuales recientes.
  Future<void> _hydratePreferences() async {
    final saved = await NanoNavModePersistence.load();
    if (saved == null || _userMutated || !mounted) return;
    state = state.copyWith(
      mode: saved.isDrawerMode
          ? NanoNavPresentationMode.drawer
          : NanoNavPresentationMode.bottomBar,
      drawerOnRight: saved.drawerOnRight,
    );
  }

  void _persist() {
    _userMutated = true;
    unawaited(
      NanoNavModePersistence.save(
        isDrawerMode: state.isDrawerMode,
        drawerOnRight: state.drawerOnRight,
      ),
    );
  }

  void _unfocusIfEditable() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null && focus.context != null) {
      final hasEditable =
          focus.context!.findAncestorWidgetOfExactType<EditableText>() != null;
      if (hasEditable) focus.unfocus();
    }
  }

  /// Convierte la navegación al modo Navigation Drawer en el lado indicado.
  void convertToDrawer({bool? onRight, bool openPanel = true}) {
    _unfocusIfEditable();
    state = state.copyWith(
      mode: NanoNavPresentationMode.drawer,
      isDrawerOpen: openPanel,
      drawerOnRight: onRight ?? state.drawerOnRight,
      isFabMenuOpen: false,
      isMinimizedPill: false,
    );
    _persist();
  }

  /// Actualiza el lado (izquierdo o derecho) del acceso superior y del panel Drawer.
  void setDrawerSide({required bool onRight}) {
    if (state.drawerOnRight == onRight) return;
    state = state.copyWith(drawerOnRight: onRight);
    _persist();
  }

  /// Convierte la navegación al modo Barra Inferior expandida y oculta el drawer lateral.
  void convertToBottomBar() {
    if (state.isDrawerOpen) _unfocusIfEditable();
    state = state.copyWith(
      mode: NanoNavPresentationMode.bottomBar,
      isDrawerOpen: false,
      isFabMenuOpen: false,
      isMinimizedPill: false,
    );
    _persist();
  }

  /// Compatibilidad: la navegación conserva destinos y FAB incluso al pedir minimizar.
  void minimizeToPill() {
    if (state.isBottomBarMode) convertToBottomBar();
  }

  /// Expande la píldora compacta de nuevo a la barra inferior completa.
  void expandFromPill() {
    if (state.isBottomBarMode) convertToBottomBar();
  }

  /// Alterna entre el modo Drawer y el modo Barra Inferior.
  void toggleMode() {
    if (state.mode == NanoNavPresentationMode.bottomBar) {
      convertToDrawer();
    } else {
      convertToBottomBar();
    }
  }

  /// Abre el menú drawer conservando el modo drawer y el lado elegido.
  void openDrawer() => convertToDrawer(openPanel: true);

  /// Cierra el menú desplegable conservando el modo drawer activo.
  void closeDrawerMenu() {
    if (!state.isDrawerOpen) return;
    _unfocusIfEditable();
    state = state.copyWith(isDrawerOpen: false);
  }

  /// Alterna el menú desplegable dentro del modo drawer.
  void toggleDrawerMenu() {
    state.isDrawerOpen ? closeDrawerMenu() : openDrawer();
  }

  /// Cierra el drawer.
  void closeDrawer() => closeDrawerMenu();

  /// Navegar descarta menús transitorios.
  void closeTransientMenus() {
    closeDrawerMenu();
    closeFabMenu();
  }

  /// Alterna el FAB pasando por las transiciones aprobadas.
  void toggleFabMenu() {
    state.isFabMenuOpen ? closeFabMenu() : openFabMenu();
  }

  /// Despliega el menú del Nano FAB.
  void openFabMenu() {
    FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(
      isDrawerOpen: false,
      isMinimizedPill: false,
      isFabMenuOpen: true,
    );
  }

  /// Oculta el menú expandible del Nano FAB.
  void closeFabMenu() {
    if (state.isFabMenuOpen) {
      state = state.copyWith(isFabMenuOpen: false);
    }
  }
}

/// Provider inyectado para la gestión de presentación de navegación.
final nanoNavModeProvider =
    StateNotifierProvider<NanoNavModeNotifier, NanoNavPresentationState>(
      (ref) => NanoNavModeNotifier(),
    );

/// Indica si un drawer local de pantalla (p. ej. ChatGptDrawer) está abierto
/// para ocultar temporalmente el dock inferior flotante y evitar solapamientos.
final nanoLocalDrawerOpenProvider = StateProvider<bool>((ref) => false);

/// Detecta el gesto ascendente deliberado para convertir la barra en drawer.
bool isNanoDrawerGesture(double dx, double dy) => dy <= -72;
