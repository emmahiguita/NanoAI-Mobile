// QUÉ: Aloja la cápsula y limita su altura al espacio disponible.
// CÓMO: Mantiene fijo el árbol del editor y permite desplazar el dock en ventanas bajas.
// POR QUÉ: Cambiar la geometría del teclado no debe reiniciar la sesión de texto.
library;

import 'package:flutter/material.dart';
import 'nano_nav_bar_arrival.dart';
import 'nano_bottom_dock.dart';
import 'nano_destination.dart';
import 'nano_keyboard_dock_gate.dart';
import 'nano_universal_input.dart';
import 'nano_dock_size_reporter.dart';

class NanoBottomDockLayer extends StatelessWidget {
  const NanoBottomDockLayer({
    super.key,
    required this.navigationVisible,
    required this.writingVisible,
    required this.onHeight,
    required this.keyboardVisible,
    required this.landscape,
    required this.media,
    required this.minimized,
    required this.searchExpanded,
    required this.dragOffset,
    required this.destination,
    required this.inputConfig,
    required this.transparent,
    required this.searchHint,
    required this.onSearch,
    required this.onVoice,
    required this.onOpenInput,
    required this.onShowNavigation,
    required this.onConvertToDrawer,
    required this.onToggleSearch,
    required this.onPointerDown,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    required this.onDestinationSelected,
  });

  final bool navigationVisible;
  final bool writingVisible;
  final ValueChanged<double> onHeight;
  final bool keyboardVisible, landscape, minimized, searchExpanded, transparent;
  final MediaQueryData media;
  final Offset dragOffset;
  final NanoDestination? destination;
  final NanoUniversalInputConfig inputConfig;
  final String searchHint;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onVoice;
  final VoidCallback onOpenInput, onShowNavigation, onConvertToDrawer;
  final VoidCallback onToggleSearch, onPointerDown, onDragStart, onDragEnd;
  final VoidCallback onDragCancel;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final ValueChanged<NanoDestination> onDestinationSelected;

  /// Mide el dock visible y conserva la fila inferior accesible en ventanas bajas.
  @override
  Widget build(BuildContext context) {
    return NanoDockSizeReporter(
      onHeight: onHeight,
      child: NanoKeyboardDockGate(
        child: SingleChildScrollView(
          primary: false,
          reverse: true,
          hitTestBehavior: HitTestBehavior.deferToChild,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
          child: NanoNavBarArrival(
            child: Center(
              child: NanoBottomDock(
                navigationVisible: navigationVisible,
                writingVisible: writingVisible,
                minimized: minimized,
                searchExpanded: searchExpanded,
                landscape: landscape,
                keyboardVisible: keyboardVisible,
                screenWidth: media.size.width,
                dragOffset: dragOffset,
                destination: destination,
                inputConfig: inputConfig,
                transparent: transparent,
                searchHint: searchHint,
                onSearch: onSearch,
                onVoice: onVoice,
                onOpenInput: onOpenInput,
                onShowNavigation: onShowNavigation,
                onConvertToDrawer: onConvertToDrawer,
                onToggleSearch: onToggleSearch,
                onPointerDown: onPointerDown,
                onDragStart: onDragStart,
                onDragUpdate: onDragUpdate,
                onDragEnd: onDragEnd,
                onDragCancel: onDragCancel,
                onDestinationSelected: onDestinationSelected,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
