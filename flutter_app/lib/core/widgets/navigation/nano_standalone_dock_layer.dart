// nano_standalone_dock_layer.dart — Dock flotante inferior para pantallas autónomas estilo iOS.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_destination.dart';
import 'nano_dock_geometry.dart';
import 'nano_drawer_router.dart';
import 'nano_fab_backdrop_barrier.dart';
import 'nano_fab_menu.dart';
import 'nano_nav_bar_arrival.dart';
import 'nano_nav_bar_container.dart';
import 'nano_nav_constants.dart';
import 'nano_nav_destinations_dock.dart';
import 'nano_nav_mode_provider.dart';

/// Capa de dock inferior flotante Liquid Glass para pantallas autónomas (`/browser`, `/chat`, `/desktop`).
/// Observa [nanoNavModeProvider], se oculta con teclado y soporta gesto de conversión a drawer.
class NanoStandaloneDockLayer extends ConsumerStatefulWidget {
  /// Altura adicional al área segura para páginas con controles junto al borde.
  static double contentReserve(
    BuildContext context,
    NanoNavPresentationState state,
  ) {
    if (!state.isBottomBarMode) return 0;
    final media = MediaQuery.of(context);
    if (media.viewInsets.bottom > 0) return 0;
    final gap = media.orientation == Orientation.landscape
        ? kNanoDockGapLandscape
        : kNanoDockGapPortrait;
    const capsule =
        NanoNavDestinationsDock.rowHeight +
        2 * NanoNavBarContainer.verticalPadding;
    // Margen de respiro (+16 dp) para que la última fila desplazable nunca quede
    // pegada ni tapada bajo la cápsula flotante Liquid Glass (sin duplicar SafeArea).
    const breathingGap = 16.0;
    return capsule + gap + breathingGap;
  }

  const NanoStandaloneDockLayer({super.key, this.selected});

  final NanoDestination? selected;

  @override
  ConsumerState<NanoStandaloneDockLayer> createState() =>
      _NanoStandaloneDockLayerState();
}

class _NanoStandaloneDockLayerState
    extends ConsumerState<NanoStandaloneDockLayer> {
  Offset _dragDelta = Offset.zero;

  /// Evalúa al terminar el arrastre si se superó el umbral para transformar el dock en drawer.
  void _onPanEnd(DragEndDetails details) {
    final delta = _dragDelta;
    setState(() => _dragDelta = Offset.zero);
    if (isNanoDrawerGesture(delta.dx, delta.dy)) {
      final onRight = delta.dx.abs() >= 48 ? delta.dx > 0 : false;
      ref
          .read(nanoNavModeProvider.notifier)
          .convertToDrawer(onRight: onRight, openPanel: true);
    }
  }

  /// Anima solo la cápsula para mantener fijos la barrera y sus límites táctiles.
  @override
  Widget build(BuildContext context) {
    final navState = ref.watch(nanoNavModeProvider);
    if (ref.watch(nanoLocalDrawerOpenProvider)) return const SizedBox.shrink();
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final keyboardVisible = media.viewInsets.bottom > 0;
    final duration = media.disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final dockGap = media.orientation == Orientation.landscape
        ? kNanoDockGapLandscape
        : kNanoDockGapPortrait;
    final maxFabMenuHeight = math.max(
      120.0,
      media.size.height - media.viewPadding.top - media.viewPadding.bottom - dockGap - 96.0,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: NanoFabBackdropBarrier(
            isOpen: navState.isFabMenuOpen && !keyboardVisible,
            onDismiss: notifier.closeFabMenu,
          ),
        ),
        Positioned(
          // El dock vive fuera del Scaffold; consume él mismo el área segura.
          left: media.viewPadding.left + 16,
          right: media.viewPadding.right + 16,
          bottom: media.viewPadding.bottom + dockGap,
          child: NanoNavBarArrival(
            child: AnimatedSlide(
              duration: duration,
              curve: Curves.easeOutCubic,
              offset: keyboardVisible ? const Offset(0, 1.8) : Offset.zero,
              // Evita AnimatedOpacity sobre BackdropFilter (previene saveLayer GPU).
              child: IgnorePointer(
                ignoring: keyboardVisible,
                child: Center(
                  key: const ValueKey('standalone_dock'),
                  child: SizedBox(
                    width: nanoNavigationWidth(context),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: maxFabMenuHeight,
                          ),
                          child: NanoFabMenu(
                            brightness: theme.brightness,
                            isOpen:
                                navState.isFabMenuOpen && !keyboardVisible,
                            bottomGap: 8,
                          ),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onPanStart: (_) => _dragDelta = Offset.zero,
                          onPanUpdate: (d) => _dragDelta += d.delta,
                          onPanEnd: _onPanEnd,
                          onPanCancel: () => _dragDelta = Offset.zero,
                          child: NanoNavBarContainer(
                            compact: true,
                            // Desactiva BackdropFilter sobre WebViews vivos (/browser).
                            allowBackdropBlur:
                                widget.selected != NanoDestination.browser,
                            radius: 999,
                            child: NanoNavDestinationsDock(
                              selected: widget.selected,
                              brightness: theme.brightness,
                              compact: true,
                              onSelect: navigateFromNanoDrawer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
