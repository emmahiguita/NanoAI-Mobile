// nano_nav_mode_state.dart — Estado inmutable de presentación de navegación.
//
// QUÉ HACE:
// Define `NanoNavPresentationMode` y `NanoNavPresentationState` para el dock inferior,
// el drawer lateral (izquierda/derecha) y el menú del FAB.
//
// CÓMO FUNCIONA:
// Modelo de valor inmutable con `copyWith` y getters semánticos (`isDrawerMode`, `isBottomBarMode`).
//
// POR QUÉ EXISTE:
// Separa el modelo de estado del notificador (`NanoNavModeNotifier`) respetando SRP y < 200 líneas.
library;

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
