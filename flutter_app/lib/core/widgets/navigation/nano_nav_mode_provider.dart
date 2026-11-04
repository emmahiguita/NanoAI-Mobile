// nano_nav_mode_provider.dart — Inyección de estado para la navegación interactiva.
// QUÉ HACE: Gestiona si la interfaz presenta Barra Inferior, Píldora Minimizada, Drawer o Menú FAB.
// CÓMO FUNCIONA: Métodos explícitos para alternar drawer, lado izquierdo/derecho, barra y menú FAB.
// POR QUÉ: Satisface DIP/SRP y preserva el estado global de navegación en todas las rutas (< 170 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

/// Modo de presentación visual de la navegación principal.
enum NanoNavPresentationMode {
  /// Barra de navegación inferior cósmica (dock flotante o píldora reducida).
  bottomBar,

  /// Navigation Drawer lateral o menú compacto de cabecera.
  drawer,
}

/// Estado inmutable de la presentación de navegación de Nano AI.
class NanoNavPresentationState {
  const NanoNavPresentationState({
    this.mode = NanoNavPresentationMode.bottomBar,
    this.isDrawerOpen = false,
    this.drawerOnRight = false,
    this.isFabMenuOpen = false,
    this.isMinimizedPill = false,
  });

  final NanoNavPresentationMode mode;
  final bool isDrawerOpen;
  final bool drawerOnRight;
  final bool isFabMenuOpen;
  final bool isMinimizedPill;

  /// El modo persiste aunque el panel esté cerrado, como un menú hamburguesa.
  bool get isDrawerMode => mode == NanoNavPresentationMode.drawer;
  bool get isBottomBarMode => mode == NanoNavPresentationMode.bottomBar;

  NanoNavPresentationState copyWith({
    NanoNavPresentationMode? mode,
    bool? isDrawerOpen,
    bool? drawerOnRight,
    bool? isFabMenuOpen,
    bool? isMinimizedPill,
  }) {
    return NanoNavPresentationState(
      mode: mode ?? this.mode,
      isDrawerOpen: isDrawerOpen ?? this.isDrawerOpen,
      drawerOnRight: drawerOnRight ?? this.drawerOnRight,
      isFabMenuOpen: isFabMenuOpen ?? this.isFabMenuOpen,
      isMinimizedPill: isMinimizedPill ?? this.isMinimizedPill,
    );
  }
}

/// Notificador de estado inyectado para la navegación adaptativa.
class NanoNavModeNotifier extends StateNotifier<NanoNavPresentationState> {
  NanoNavModeNotifier() : super(const NanoNavPresentationState());

  /// Convierte la navegación al modo Navigation Drawer en el lado indicado.
  void convertToDrawer({bool? onRight, bool openPanel = true}) {
    FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(
      mode: NanoNavPresentationMode.drawer,
      isDrawerOpen: openPanel,
      drawerOnRight: onRight ?? state.drawerOnRight,
      isFabMenuOpen: false,
      isMinimizedPill: false,
    );
  }

  /// Actualiza el lado (izquierdo o derecho) del acceso superior y del panel Drawer.
  void setDrawerSide({required bool onRight}) {
    if (state.drawerOnRight == onRight) return;
    state = state.copyWith(drawerOnRight: onRight);
  }

  /// Convierte la navegación al modo Barra Inferior expandida y oculta el drawer lateral.
  void convertToBottomBar() {
    if (state.isDrawerOpen) FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(
      mode: NanoNavPresentationMode.bottomBar,
      isDrawerOpen: false,
      isFabMenuOpen: false,
      isMinimizedPill: false,
    );
  }

  /// Compatibilidad: la navegacion conserva destinos y FAB incluso al pedir minimizar.
  void minimizeToPill() {
    if (state.isBottomBarMode) convertToBottomBar();
  }

  /// Expande la píldora compacta de nuevo a la barra inferior completa.
  void expandFromPill() {
    if (state.isBottomBarMode) convertToBottomBar();
  }

  /// Entra al drawer o alterna su panel; restaurar barra pertenece al botón oficial.
  void toggleMode() {
    if (state.mode == NanoNavPresentationMode.bottomBar) {
      convertToDrawer();
    } else {
      toggleDrawerMenu();
    }
  }

  /// Abre el menú drawer conservando el modo drawer y el lado elegido.
  void openDrawer() => convertToDrawer(openPanel: true);

  /// Cierra el panel y su buscador sin cambiar el modo de presentación elegido.
  void closeDrawerMenu() {
    if (!state.isDrawerOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(isDrawerOpen: false);
  }

  /// Alterna el menú desplegable dentro del modo drawer.
  void toggleDrawerMenu() {
    state.isDrawerOpen ? closeDrawerMenu() : openDrawer();
  }

  /// Atrás cierra solamente el panel; el botón oficial conserva el modo drawer.
  void closeDrawer() => closeDrawerMenu();

  /// Navegar descarta paneles transitorios, conservando el modo drawer y su lado.
  void closeTransientMenus() {
    closeDrawerMenu();
    closeFabMenu();
  }

  /// Alterna el FAB pasando por las transiciones que excluyen el drawer.
  void toggleFabMenu() {
    state.isFabMenuOpen ? closeFabMenu() : openFabMenu();
  }

  /// Despliega el FAB en modo barra, sin drawer, píldora ni teclado persistentes.
  void openFabMenu() {
    if (state.isDrawerMode) return;
    FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(
      mode: NanoNavPresentationMode.bottomBar,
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

/// Un gesto horizontal o ascendente deliberado abre el drawer; el scroll vertical no cambia el modo.
bool isNanoDrawerGesture(double dx, double dy) =>
    (dx.abs() >= 72 && dx.abs() > dy.abs() * 1.5) ||
    (dy <= -56 && dy.abs() > dx.abs() * 1.15);
