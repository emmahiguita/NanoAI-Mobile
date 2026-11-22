part of 'nano_plasma_owl.dart';

/// Compone las 5 capas ópticas de `NanoPlasmaOwl`:
/// sombra perlada, plumaje real recortado, plasma GLSL, rostro original protegido
/// (sin estiramiento ni aplastamiento) y borde iridiscente con partículas.
Widget _buildNanoPlasmaOwlView({
  required BuildContext context,
  required NanoPlasmaOwl widget,
  required ui.FragmentShader? shader,
  required Offset position,
  required double energy,
  required double time,
  required double bounce,
  required double burst,
  required bool reduced,
  required VoidCallback onTap,
  required GestureDragStartCallback onPanStart,
  required GestureDragUpdateCallback onPanUpdate,
  required GestureDragEndCallback onPanEnd,
  required VoidCallback onPanCancel,
}) {
  final s = widget.size;
  final clipper = _NanoPlasmaBlobClipper(
    direction: position,
    energy: energy,
    time: time,
    bounce: bounce,
    breathing: _nanoPlasmaBreathing(time),
  );
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final decodeWidth = math.min(384, math.max(128, (s * dpr * 1.4).ceil()));

  final visual = RepaintBoundary(
    child: SizedBox.square(
      dimension: s,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _NanoPlasmaShadow(clipper)),
          ClipPath(
            clipper: clipper,
            child: Image.asset(
              widget.featherAsset,
              fit: BoxFit.cover,
              cacheWidth: decodeWidth,
              filterQuality: FilterQuality.medium,
            ),
          ),
          if (shader != null && !reduced)
            CustomPaint(
              painter: _NanoPlasmaShaderPainter(
                clipper: clipper,
                shader: shader,
                time: time,
                energy: energy,
                burst: burst,
              ),
            ),
          Center(
            child: Transform.translate(
              offset: position * (s * 0.008),
              child: Image.asset(
                widget.poseAsset,
                width: s * 0.84,
                height: s * 0.84,
                fit: BoxFit.contain,
                cacheWidth: decodeWidth,
                gaplessPlayback: true,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          CustomPaint(
            painter: _NanoPlasmaEdgeParticles(
              clipper: clipper,
              time: time,
              burst: reduced ? 0 : burst,
              energy: energy,
            ),
          ),
        ],
      ),
    ),
  );

  if (!widget.enableGestures) return visual;
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    onPanStart: onPanStart,
    onPanUpdate: onPanUpdate,
    onPanEnd: onPanEnd,
    onPanCancel: onPanCancel,
    child: visual,
  );
}
