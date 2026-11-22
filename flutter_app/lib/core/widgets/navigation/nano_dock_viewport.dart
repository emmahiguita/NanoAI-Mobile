import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'nano_nav_constants.dart';
import 'nano_shell_bar_scope.dart';

/// Calcula el espacio del contenido y del dock sin cambiar el padre del editor.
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
  });

  final Widget child;
  final Widget? dock, barrier;
  final double scrollReserve;
  final bool fullBleed, protectTop, reserveDockSpace;

  /// Mantiene contenido, barrera y dock en capas estables con una sola reserva inferior.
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

enum _DockSlot { content, barrier, dock }

/// Mide el dock y coloca el contenido en el espacio restante del mismo frame.
class _NanoDockLayout extends MultiChildLayoutDelegate {
  _NanoDockLayout({
    required this.keyboardInset,
    required this.dockGap,
    required this.fullBleed,
    required this.reserveInLayout,
  });

  final double keyboardInset, dockGap;
  final bool fullBleed, reserveInLayout;

  /// Usa el alto visible del dock para que un campo local no deje un hueco.
  @override
  void performLayout(Size size) {
    final aboveKeyboard = math.max(0.0, size.height - keyboardInset);
    final dockBottom = math.max(0.0, aboveKeyboard - dockGap);
    var contentHeight = fullBleed ? size.height : aboveKeyboard;

    if (hasChild(_DockSlot.dock)) {
      const contentGap = 8.0;
      final maxDockHeight = reserveInLayout
          ? math.max(
              0.0,
              math.min(dockBottom - contentGap, aboveKeyboard * .75),
            )
          : dockBottom;
      final dockSize = layoutChild(
        _DockSlot.dock,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: maxDockHeight,
        ),
      );
      final dockTop = dockBottom - dockSize.height;
      positionChild(_DockSlot.dock, Offset(0, dockTop));
      if (reserveInLayout && dockSize.height > 0) {
        contentHeight = dockTop - contentGap;
      }
    }

    layoutChild(
      _DockSlot.content,
      BoxConstraints.tight(Size(size.width, contentHeight)),
    );
    if (hasChild(_DockSlot.barrier)) {
      layoutChild(_DockSlot.barrier, BoxConstraints.tight(size));
    }
  }

  /// Recalcula la geometría cuando cambian los insets o la política de reserva.
  @override
  bool shouldRelayout(_NanoDockLayout oldDelegate) =>
      keyboardInset != oldDelegate.keyboardInset ||
      dockGap != oldDelegate.dockGap ||
      fullBleed != oldDelegate.fullBleed ||
      reserveInLayout != oldDelegate.reserveInLayout;
}
