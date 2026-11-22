// nano_bottom_dock.dart — Presentación animada del dock inferior.
// QUÉ HACE: Dibuja el panel de navegación inferior y el panel de escritura/búsqueda.
// CÓMO FUNCIONA: Recibe estado y callbacks; alinea el ancho de ambas cápsulas Liquid Glass.
// POR QUÉ: Mantiene siempre visible la navegación principal separada de la barra de escritura (< 165 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_destination.dart';
import 'nano_multi_use_nav_bar.dart';
import 'nano_nav_mini_pill.dart';
import 'nano_universal_input.dart';

class NanoBottomDock extends ConsumerWidget {
  const NanoBottomDock({
    super.key,
    this.navigationVisible = true,
    this.writingVisible = true,
    required this.minimized,
    required this.searchExpanded,
    required this.landscape,
    required this.keyboardVisible,
    required this.screenWidth,
    required this.dragOffset,
    required this.destination,
    required this.inputConfig,
    required this.transparent,
    required this.searchHint,
    required this.onShowNavigation,
    required this.onOpenInput,
    required this.onToggleSearch,
    required this.onDestinationSelected,
    required this.onPointerDown,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    this.onSearch,
    this.onVoice,
    this.onConvertToDrawer,
  });

  final bool navigationVisible;
  final bool writingVisible;
  final bool minimized, searchExpanded, landscape, keyboardVisible, transparent;
  final double screenWidth;
  final Offset dragOffset;
  final NanoDestination? destination;
  final NanoUniversalInputConfig inputConfig;
  final String searchHint;
  final VoidCallback onShowNavigation, onToggleSearch, onPointerDown;
  final VoidCallback onOpenInput, onDragStart, onDragEnd, onDragCancel;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final ValueChanged<NanoDestination> onDestinationSelected;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onVoice, onConvertToDrawer;

  @override
  /// Evita capsulas vacias o duplicadas mientras el drawer ocupa la navegacion.
  Widget build(BuildContext context, WidgetRef ref) {
    final drawerOpen = ref.watch(
      nanoNavModeProvider.select((s) => s.isDrawerOpen),
    );
    final localDrawerOpen = ref.watch(nanoLocalDrawerOpenProvider);
    if (drawerOpen ||
        localDrawerOpen ||
        (!navigationVisible &&
            (minimized ||
                (!searchExpanded && inputConfig.toolControls == null)))) {
      return const SizedBox.shrink();
    }
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          for (final child in previous)
            IgnorePointer(child: ExcludeSemantics(child: child)),
          if (current != null) current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: minimized
          ? NanoNavMiniPill(
              key: const ValueKey('minimized'),
              semanticLabel: 'Mostrar navegación',
              toolContext: inputConfig.toolContext,
              destination: destination ?? NanoDestination.automation,
              onExpand: onShowNavigation,
            )
          : _expandedDock(context),
    );
  }

  /// Conserva la capsula anclada: arrastrar no la desplaza sobre el contenido.
  Widget _expandedDock(BuildContext context) {
    final available = (screenWidth - (landscape ? 56 : 44)).clamp(
      0.0,
      double.infinity,
    );
    final desired = (landscape ? 380.0 : 308.0);
    final width = desired.clamp(0.0, available).toDouble();
    return Listener(
      key: const ValueKey('expanded'),
      onPointerDown: (_) {
        if (!searchExpanded) onDragStart();
      },
      onPointerUp: (_) {
        if (!searchExpanded) onPointerDown();
      },
      onPointerCancel: (_) {
        if (!searchExpanded) onPointerDown();
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: width,
        child: NanoMultiUseNavBar(
          dragOffset: Offset.zero,
          onDragStart: onDragStart,
          onDragUpdate: onDragUpdate,
          onDragEnd: onDragEnd,
          onDragCancel: onDragCancel,
          navigationVisible: navigationVisible,
          writingVisible: writingVisible,
          selected: destination,
          searchExpanded: searchExpanded,
          keyboardVisible: keyboardVisible,
          onToggleSearch: onToggleSearch,
          transparent: transparent,
          inputConfig: inputConfig,
          searchHint: searchHint,
          onSearch: onSearch,
          onVoice: onVoice,
          onDestinationSelected: onDestinationSelected,
          onConvertToDrawer: onConvertToDrawer,
        ),
      ),
    );
  }
}
