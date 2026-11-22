part of 'nano_liquid_motion.dart';

/// Compone las 5 capas ópticas coordinadas de `NanoLiquidMotion`:
/// sombra sincronizada, membrana de plumaje recortada, plasma GLSL, rostro
/// geométricamente intacto (ojos/pico sin estiramiento) y bisel con partículas.
Widget _buildNanoLiquidStack({
  required NanoLiquidMotion widget,
  required ui.FragmentProgram? plasmaProgram,
  required double time,
  required Offset drag,
  required Offset vel,
  required double bounce,
  required List<_NanoParticle> particles,
  required BuildContext context,
}) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final cachePx = (widget.size * dpr * 1.25).round().clamp(64, 384);
  final energy = (drag.distance + vel.distance * 0.12).clamp(0.0, 1.0);
  final dir = drag.distanceSquared > 0.0001 ? drag / drag.distance : Offset.zero;
  final faceShift = Offset(
    (drag.dx * widget.size * 0.03).clamp(-3.5, 3.5),
    (drag.dy * widget.size * 0.03).clamp(-3.5, 3.5),
  );
  final faceScale = (1.0 + bounce * 0.035).clamp(0.95, 1.06);

  return RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size.square(widget.size),
            painter: _NanoShadowPainter(
              time: time,
              energy: energy,
              direction: dir,
              bounce: bounce,
              reduceMotion: widget.reduceMotion,
            ),
          ),
          ClipPath(
            clipper: _NanoBlobClipper(
              time: time,
              energy: energy,
              direction: dir,
              bounce: bounce,
              reduceMotion: widget.reduceMotion,
            ),
            child: Image.asset(
              widget.featherAsset,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              cacheWidth: cachePx,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
          ),
          if (widget.plasma && !widget.reduceMotion)
            CustomPaint(
              size: Size.square(widget.size),
              painter: _NanoPlasmaPainter(
                program: plasmaProgram,
                time: time,
                energy: energy,
                direction: dir,
                bounce: bounce,
                reduceMotion: widget.reduceMotion,
              ),
            ),
          // Rostro estable: ojos, pico y anillos nunca se deforman.
          Transform.translate(
            offset: faceShift,
            child: Transform.scale(
              scale: faceScale,
              child: ClipOval(
                child: Image.asset(
                  widget.poseAsset,
                  width: widget.size * 0.86,
                  height: widget.size * 0.86,
                  fit: BoxFit.cover,
                  cacheWidth: cachePx,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
          CustomPaint(
            size: Size.square(widget.size),
            painter: _NanoRimPainter(
              time: time,
              energy: energy,
              direction: dir,
              bounce: bounce,
              reduceMotion: widget.reduceMotion,
              particles: particles,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Despacha callbacks de swipe direccional según velocidad de lanzamiento.
bool _dispatchNanoSwipe(NanoLiquidMotion widget, Offset velocity) {
  if (velocity.distance <= 180) return false;
  if (velocity.dy.abs() >= velocity.dx.abs()) {
    if (velocity.dy < 0) widget.onSwipeUp?.call();
    if (velocity.dy > 0) widget.onSwipeDown?.call();
  } else {
    if (velocity.dx < 0) widget.onSwipeLeft?.call();
    if (velocity.dx > 0) widget.onSwipeRight?.call();
  }
  return true;
}

/// Envuelve el stack visual en un `GestureDetector` solo cuando `enableGestures` es true,
/// evitando colisiones con el gesto de arrastre del botón flotante de la barra.
Widget _wrapNanoLiquidGestures({
  required NanoLiquidMotion widget,
  required Widget child,
  required VoidCallback onTap,
  required VoidCallback onPanStart,
  required ValueChanged<DragUpdateDetails> onPanUpdate,
  required ValueChanged<DragEndDetails> onPanEnd,
  required VoidCallback onPanCancel,
}) {
  if (!widget.enableGestures) return child;
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    onPanStart: (_) => onPanStart(),
    onPanUpdate: onPanUpdate,
    onPanEnd: onPanEnd,
    onPanCancel: onPanCancel,
    child: child,
  );
}
