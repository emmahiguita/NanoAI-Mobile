// nano_nav_mode_provider.dart — Inyección de estado para la navegación interactiva.
// QUÉ HACE: Gestiona si la interfaz presenta Barra Inferior, Píldora Minimizada, Drawer o Menú FAB.
// CÓMO FUNCIONA: Métodos explícitos para alternar drawer, lado izquierdo/derecho, barra y menú FAB.
// POR QUÉ: Satisface DIP/SRP y preserva el estado global de navegación en todas las rutas (< 175 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

/// Modo de presentación visual de la navegación principal de Nano AI.
enum NanoNavPresentationMode {
  /// Barra de navegación inferior cósmica (dock flotante estilo Liquid Glass).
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
    FocusManager.instance.primaryFocus?.unfocus();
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
