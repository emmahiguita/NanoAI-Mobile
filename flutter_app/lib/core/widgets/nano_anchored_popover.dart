import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'glass_surface.dart';

/// QUÉ HACE: Despliega un menú o panel flotante anclado al botón origen (superior o inferior).
/// CÓMO FUNCIONA: Mide el `RenderBox` del ancla, envuelve en `Overlay.wrap` contra errores
/// "No Overlay" y ajusta posición/escala según espacio útil y teclado.
/// POR QUÉ EXISTE: Reemplaza `BottomSheet` pesados por un popover contextual limpio (< 199 líneas).
Future<T?> showNanoAnchoredPopover<T>({
  required BuildContext anchorContext,
  required WidgetBuilder builder,
  required String label,
  double maxWidth = 320,
  double maxHeight = 420,
  double borderWidth = 1.2,
  bool preferBelow = false,
}) {
  final navigator = Navigator.of(anchorContext, rootNavigator: true);
  final themes = InheritedTheme.capture(
    from: anchorContext,
    to: navigator.context,
  );
  final box = anchorContext.findRenderObject();
  final media = MediaQuery.of(anchorContext);

  final fallback = preferBelow
      ? Rect.fromLTWH(
          math.max(16, media.size.width - 56),
          media.padding.top + 8,
          40,
          40,
        )
      : Rect.fromLTWH(
          16,
          media.size.height - media.viewInsets.bottom - 64,
          48,
          48,
        );

  bool isValidButtonBox(RenderObject? candidate) =>
      candidate is RenderBox &&
      candidate.attached &&
      candidate.hasSize &&
      !candidate.size.isEmpty &&
      candidate.size.height <= media.size.height * 0.35;

  final initial = isValidButtonBox(box)
      ? (box as RenderBox).localToGlobal(Offset.zero) & box.size
      : fallback;
  Rect currentAnchor() => isValidButtonBox(box)
      ? (box as RenderBox).localToGlobal(Offset.zero) & box.size
      : initial;

  final reduced = media.disableAnimations;
  final scaleAlign = preferBelow ? Alignment.topRight : Alignment.bottomLeft;

  return showGeneralDialog<T>(
    context: anchorContext,
    requestFocus: false,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(anchorContext).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: reduced ? Duration.zero : const Duration(milliseconds: 180),
    pageBuilder: (route, _, _) => themes.wrap(
      Builder(
        builder: (context) {
          final viewport = MediaQuery.of(context);
          final animation = ModalRoute.of(route)!.animation!;
          return CustomSingleChildLayout(
            delegate: _PopoverPlacement(
              currentAnchor(),
              viewport.padding,
              viewport.viewInsets.bottom,
              Directionality.of(context),
              maxWidth,
              maxHeight,
              preferBelow,
            ),
            child: ScaleTransition(
              alignment: scaleAlign,
              scale: animation.drive(
                Tween(begin: .96, end: 1.0).chain(CurveTween(curve: Curves.easeOutCubic)),
              ),
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                namesRoute: true,
                label: label,
                // Envuelve con Overlay.wrap para evitar el error visual "No Overlay widget found"
                // (cajas rojas con texto amarillo) en Tooltips, TextFields e IconButtons hijos.
                child: Material(
                  type: MaterialType.transparency,
                  child: Overlay.wrap(
                    child: GlassSurface(
                      interactive: false,
                      radius: 22,
                      blur: 16,
                      borderWidth: borderWidth,
                      padding: const EdgeInsets.all(8),
                      child: AnimatedSize(
                        duration: reduced ? Duration.zero : const Duration(milliseconds: 170),
                        curve: Curves.easeOutCubic,
                        alignment: scaleAlign,
                        child: Builder(builder: builder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Calcula las restricciones y coordenadas exactas del popover anclado.
class _PopoverPlacement extends SingleChildLayoutDelegate {
  _PopoverPlacement(
    this.anchor,
    this.padding,
    this.keyboard,
    this.direction,
    this.maxWidth,
    this.maxHeight,
    this.preferBelow,
  );
  final Rect anchor;
  final EdgeInsets padding;
  final double keyboard;
  final TextDirection direction;
  final double maxWidth, maxHeight;
  final bool preferBelow;

  Rect _available(Size size) => Rect.fromLTRB(
    padding.left + 8,
    padding.top + 8,
    math.max(padding.left + 8, size.width - padding.right - 8),
    math.max(padding.top + 8, size.height - math.max(padding.bottom, keyboard) - 8),
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = _available(constraints.biggest);
    final width = math.min(maxWidth, room.width);
    final adjacentHeight = math
        .max(anchor.top - room.top - 8, room.bottom - anchor.bottom - 8)
        .clamp(0.0, room.height);
    // En horizontal, si el espacio adyacente bajo el botón es menor a 220 dp,
    // usa la altura útil del viewport para evitar comprimir menús emergentes.
    return BoxConstraints(
      minWidth: math.min(240, width),
      maxWidth: width,
      maxHeight: math.min(
        maxHeight,
        preferBelow && adjacentHeight >= 220 ? adjacentHeight : room.height,
      ),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = _available(size);
    final alignRight =
        direction == TextDirection.rtl || anchor.center.dx > size.width * 0.5;
    final preferredX = alignRight ? anchor.right - childSize.width : anchor.left;
    final above = anchor.top - childSize.height - 8;
    final below = anchor.bottom + 8;
    final fitsBelow = below + childSize.height <= room.bottom;
    final preferredY = preferBelow && fitsBelow
        ? below
        : above >= room.top
        ? above
        : fitsBelow
        ? below
        : room.top;
    return Offset(
      preferredX.clamp(room.left, math.max(room.left, room.right - childSize.width)),
      preferredY.clamp(room.top, math.max(room.top, room.bottom - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_PopoverPlacement old) =>
      anchor != old.anchor ||
      padding != old.padding ||
      keyboard != old.keyboard ||
      direction != old.direction ||
      maxWidth != old.maxWidth ||
      maxHeight != old.maxHeight ||
      preferBelow != old.preferBelow;
}
