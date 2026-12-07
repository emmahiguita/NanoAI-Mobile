// nano_dock_viewport.dart — Layout dedicado del viewport, barrera, menú FAB y dock.
// QUÉ HACE: Coloca contenido, barrera óptica, dock y menú FAB sin dobles insets ni distorsión.
// CÓMO FUNCIONA: Mide únicamente la cápsula del dock en _DockSlot.dock y ancla _DockSlot.fabMenu
// sobre ella, de modo que abrir o cerrar el FAB nunca aplasta el contenido ni altera _dockHeight.
// POR QUÉ EXISTE: Garantiza que la última fila desplazable nunca quede oculta bajo el dock (SRP).
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'nano_nav_constants.dart';
import 'nano_shell_bar_scope.dart';

/// Calcula el espacio del contenido, el dock y el menú FAB sin desmontar editores.
///
/// 1. Qué hace: Organiza contenido, barrera, menú FAB y dock en capas deterministas.
/// 2. Para qué sirve: Evita solapamientos de la última fila bajo el dock y previene que
///    la apertura del menú FAB comprima el contenido o dispare relayouts globales.
/// 3. Cómo funciona: [CustomMultiChildLayout] mide `_DockSlot.dock`, ajusta `contentHeight`
///    o propaga `bottomReserve` por `MediaQuery`, y posiciona `_DockSlot.fabMenu` encima.
/// 4. Entradas y salidas: Recibe [child], [scrollReserve], [reserveDockSpace], [dock], [barrier] y [fabMenu].
/// 5. Dependencias: [NanoShellBarScope], [kNanoDockGapPortrait], [kNanoDockGapLandscape].
/// 6. Estado modificado: Widget sin estado propio; proyecta `MediaQuery` con reserva única.
/// 7. Errores controlados: Protege contra alturas negativas (`math.max(0.0, ...)`) y notch superior.
/// 8. Responsabilidad arquitectónica: Core/Presentation (motor geométrico del shell con dock).
class NanoDockViewport extends StatelessWidget {
  const NanoDockViewport({
    super.key,
    required this.child,
    required this.scrollReserve,
    required this.reserveDockSpace,
    required this.fullBleed,
    required this.protectTop,
    this.dock,
    this.barrier,
    this.fabMenu,
  });

  final Widget child;
  final Widget? dock, barrier, fabMenu;
  final double scrollReserve;
  final bool fullBleed, protectTop, reserveDockSpace;

  /// Mantiene contenido, barrera, menú FAB y dock en capas estables con reserva única.
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final reserveInLayout = reserveDockSpace && dock != null;
    final bottomReserve = fullBleed || keyboardInset > 0 || reserveInLayout
        ? 0.0
        : scrollReserve;
    final dockGap = keyboardInset > 0
        ? 8.0
        : media.padding.bottom +
              (media.orientation == Orientation.landscape
                  ? kNanoDockGapLandscape
                  : kNanoDockGapPortrait);

    return CustomMultiChildLayout(
      delegate: _NanoDockLayout(
        keyboardInset: keyboardInset,
        dockGap: dockGap,
        topSafeInset: media.padding.top,
        fullBleed: fullBleed,
        reserveInLayout: reserveInLayout,
      ),
      children: [
        LayoutId(
          id: _DockSlot.content,
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(
                bottom: reserveInLayout
                    ? 0
                    : media.padding.bottom + bottomReserve,
              ),
              viewPadding: media.viewPadding.copyWith(
                bottom: reserveInLayout
                    ? 0
                    : media.viewPadding.bottom + bottomReserve,
              ),
              viewInsets: media.viewInsets.copyWith(
                bottom: fullBleed ? keyboardInset : 0,
              ),
            ),
            child: SafeArea(
              top: protectTop && !fullBleed,
              bottom: false,
              // Mantiene un ancestro estable para no desmontar editores ni el
              // Búho AI flotante cuando aparece o se oculta el teclado virtual.
              child: NanoShellBarScope.consumed(
                consumed: reserveInLayout,
                child: child,
              ),
            ),
          ),
        ),
        if (barrier case final overlay?)
          LayoutId(
            key: const ValueKey(_DockSlot.barrier),
            id: _DockSlot.barrier,
            child: overlay,
          ),
        if (fabMenu case final menu?)
          LayoutId(
            key: const ValueKey(_DockSlot.fabMenu),
            id: _DockSlot.fabMenu,
            child: menu,
          ),
        if (dock case final bottom?)
          LayoutId(
            key: const ValueKey(_DockSlot.dock),
            id: _DockSlot.dock,
            child: bottom,
          ),
      ],
    );
  }
}

enum _DockSlot { content, barrier, fabMenu, dock }

/// Mide únicamente la cápsula del dock y ancla el menú FAB por encima sin distorsionar el fondo.
class _NanoDockLayout extends MultiChildLayoutDelegate {
  _NanoDockLayout({
    required this.keyboardInset,
    required this.dockGap,
    required this.topSafeInset,
    required this.fullBleed,
    required this.reserveInLayout,
  });

  final double keyboardInset, dockGap, topSafeInset;
  final bool fullBleed, reserveInLayout;

  /// Calcula la geometría en un solo pase sin que el menú FAB altere el espacio del contenido.
  @override
  void performLayout(Size size) {
    final aboveKeyboard = math.max(0.0, size.height - keyboardInset);
    final dockBottom = math.max(0.0, aboveKeyboard - dockGap);
    var contentHeight = fullBleed ? size.height : aboveKeyboard;
    var dockTop = dockBottom;

    if (hasChild(_DockSlot.dock)) {
      const contentGap = 8.0;
      final maxDockHeight = reserveInLayout
          ? math.max(0.0, math.min(dockBottom - contentGap, aboveKeyboard * .75))
          : dockBottom;
      final dockSize = layoutChild(
        _DockSlot.dock,
        BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: maxDockHeight),
      );
      dockTop = dockBottom - dockSize.height;
      positionChild(_DockSlot.dock, Offset(0, dockTop));
      if (reserveInLayout && dockSize.height > 0) {
        contentHeight = math.max(0.0, dockTop - contentGap);
      }
    }

    layoutChild(_DockSlot.content, BoxConstraints.tight(Size(size.width, contentHeight)));
    if (hasChild(_DockSlot.barrier)) {
      layoutChild(_DockSlot.barrier, BoxConstraints.tight(size));
    }
    if (hasChild(_DockSlot.fabMenu)) {
      // Ancla el menú FAB justo encima del dock respetando la barra de estado superior.
      final maxMenuHeight = math.max(0.0, dockTop - topSafeInset - 12.0);
      final menuSize = layoutChild(
        _DockSlot.fabMenu,
        BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: maxMenuHeight),
      );
      positionChild(
        _DockSlot.fabMenu,
        Offset(0, math.max(topSafeInset + 8.0, dockTop - menuSize.height)),
      );
    }
  }

  /// Recalcula la geometría cuando cambian los insets o la política de reserva.
  @override
  bool shouldRelayout(_NanoDockLayout oldDelegate) =>
      keyboardInset != oldDelegate.keyboardInset ||
      dockGap != oldDelegate.dockGap ||
      topSafeInset != oldDelegate.topSafeInset ||
      fullBleed != oldDelegate.fullBleed ||
      reserveInLayout != oldDelegate.reserveInLayout;
}
