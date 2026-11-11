// nano_standalone_dock_layer.dart — Dock flotante inferior para pantallas autónomas estilo iOS.
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_destination.dart';
import 'nano_dock_geometry.dart';
import 'nano_drawer_router.dart';
import 'nano_fab_menu.dart';
import 'nano_nav_bar_arrival.dart';
import 'nano_nav_bar_container.dart';
import 'nano_nav_constants.dart';
import 'nano_nav_destinations_dock.dart';
import 'nano_nav_mini_pill.dart';
import 'nano_nav_mode_provider.dart';

/// Capa de dock inferior flotante Liquid Glass para pantallas fuera de `ScaffoldShell`.
///
/// 1. Qué hace: Despliega la cápsula de navegación sin bordes o la píldora minimizada
///    en pantallas autónomas (`/browser`, `/chat`, `/desktop`, `/business`).
/// 2. Para qué sirve: Mantiene la continuidad del sistema de navegación universal sin
///    duplicar `ScaffoldShell` ni introducir bordes oscuros.
/// 3. Cómo funciona: Observa [nanoNavModeProvider], oculta el dock cuando aparece el
///    teclado y envuelve [NanoNavDestinationsDock] en un [NanoNavBarContainer] con radio `999`.
/// 4. Entradas y salidas: Recibe el destino [selected] y despacha rutas vía [navigateFromNanoDrawer].
/// 5. Dependencias: Riverpod, [NanoNavBarContainer], [NanoNavDestinationsDock], [NanoNavMiniPill].
/// 6. Estado modificado: Acumula `_dragDelta` para detectar el gesto de conversión a drawer.
/// 7. Errores controlados: Respeta `media.disableAnimations` y bloquea toques con teclado activo.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (dock para rutas standalone).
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
    final label = Theme.of(context).textTheme.labelMedium;
    final labelHeight =
        media.textScaler.scale(label?.fontSize ?? 12) * (label?.height ?? 1.3);
    final pill = NanoNavMiniPill.heightForLabel(labelHeight);
    return (state.isMinimizedPill ? pill : capsule) + gap;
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
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final keyboardVisible = media.viewInsets.bottom > 0;
    final duration = media.disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Stack(
      children: [
        if (navState.isFabMenuOpen && !keyboardVisible)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: notifier.closeFabMenu,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: ColoredBox(
                  color:
                      (theme.brightness == Brightness.dark
                              ? Colors.black
                              : const Color(0xFF0F172A))
                          .withValues(alpha: 0.58),
                ),
              ),
            ),
          ),
        Positioned(
          // El dock vive fuera del Scaffold; consume él mismo el área segura.
          left: media.viewPadding.left + 16,
          right: media.viewPadding.right + 16,
          bottom:
              media.viewPadding.bottom +
              (media.orientation == Orientation.landscape
                  ? kNanoDockGapLandscape
                  : kNanoDockGapPortrait),
          child: NanoNavBarArrival(
            child: AnimatedSlide(
              duration: duration,
              curve: Curves.easeOutCubic,
              offset: keyboardVisible ? const Offset(0, 1.4) : Offset.zero,
              child: AnimatedOpacity(
                duration: duration,
                curve: Curves.easeOut,
                opacity: keyboardVisible ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: keyboardVisible,
                  child: AnimatedSwitcher(
                    duration: duration,
                    reverseDuration: duration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.88,
                        end: 1.0,
                      ).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: navState.isMinimizedPill
                        ? Center(
                            key: const ValueKey('standalone_pill'),
                            child: NanoNavMiniPill(
                              semanticLabel: 'Mostrar navegación',
                              destination:
                                  widget.selected ?? NanoDestination.automation,
                              onExpand: notifier.expandFromPill,
                            ),
                          )
                        : Center(
                            key: const ValueKey('standalone_dock'),
                            child: SizedBox(
                              width: nanoNavigationWidth(context),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (navState.isFabMenuOpen) ...[
                                    NanoFabMenu(brightness: theme.brightness),
                                    const SizedBox(height: 10),
                                  ],
                                  GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onPanStart: (_) => _dragDelta = Offset.zero,
                                    onPanUpdate: (d) => _dragDelta += d.delta,
                                    onPanEnd: _onPanEnd,
                                    onPanCancel: () => _dragDelta = Offset.zero,
                                    child: NanoNavBarContainer(
                                      compact: true,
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
          ),
        ),
      ],
    );
  }
}
