part of 'nano_navigation_owl_face.dart';

/// Dibuja la masa orgánica blanca deformable usando la textura completa de
/// plumaje (`ImageShader`) con estiramiento direccional anisotrópico hacia
/// `lookVector`, doble reflejo especular Liquid Glass y respiración calmada al dormir.
class _WhiteLiquidHaloPainter extends CustomPainter {
  const _WhiteLiquidHaloPainter({
    required this.phase,
    required this.morph,
    required this.lookVector,
    required this.dark,
    required this.active,
    required this.pressed,
    required this.isSleeping,
    this.featherTexture,
    this.waterProgram,
  });

  final double phase;
  final double morph;
  final Offset lookVector;
  final bool dark;
  final bool active;
  final bool pressed;
  final bool isSleeping;
  final ui.Image? featherTexture;
  final ui.FragmentProgram? waterProgram;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final program = waterProgram;
    final tex = featherTexture;
    // En equipos de ≤ 4 GB (isLowRam) usa el camino vectorial ligero con ImageShader
    // para reservar el 100 % de las unidades ALU del GPU al scroll y al video.
    if (program != null &&
        tex != null &&
        !NanoDevicePerformanceTier.instance.isLowRam) {
      final shader = (_sharedLiquidWaterShader ??= program.fragmentShader())
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, phase)
        ..setFloat(3, lookVector.dx)
        ..setFloat(4, lookVector.dy)
        ..setFloat(5, isSleeping ? 0.12 : morph.clamp(0.0, 1.0))
        ..setFloat(6, dark ? 1.0 : 0.0)
        ..setFloat(7, 0.0)
        ..setImageSampler(0, tex);
      canvas.drawRect(rect, Paint()..shader = shader);
      return;
    }

    final center = Offset(size.width / 2, size.height / 2);
    // Misma reserva exterior que el shader para que el contorno pueda estirarse.
    final baseRadius = math.min(size.width, size.height) * (0.435 / 1.18);
    final path = _buildMorphingMembranePath(center, baseRadius);

    // Relleno completo con la textura real de plumas sin bordes ni anillos perimetrales.
    if (tex != null) {
      final motionScale = isSleeping ? 0.35 : 1.0;
      final scaleX = (size.width / tex.width) * (1.08 + 0.10 * morph);
      final scaleY = (size.height / tex.height) * (1.08 - 0.05 * morph);
      final driftX =
          (math.sin(phase) * 3.0 + lookVector.dx * 4.5) * motionScale;
      final driftY =
          (math.cos(phase) * 2.2 + lookVector.dy * 3.5) * motionScale;
      final matrix = Float64List.fromList([
        scaleX,
        0,
        0,
        0,
        0,
        scaleY,
        0,
        0,
        0,
        0,
        1,
        0,
        driftX,
        driftY,
        0,
        1,
      ]);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..shader = ImageShader(tex, TileMode.mirror, TileMode.mirror, matrix),
      );
    } else {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFFF6F3FA),
      );
    }
  }

  /// Contorno circular orgánico sin deformación anisotrópica ni cola estirada,
  /// para acompañar al rostro 8K en proporción 1:1 en todo momento.
  Path _buildMorphingMembranePath(Offset center, double baseRadius) {
    final path = Path();
    const steps = 64;
    final subtleWave = isSleeping ? 0.008 : 0.012;
    for (var i = 0; i <= steps; ++i) {
      final a = (i % steps) * (math.pi * 2 / steps);
      final organic = 1.0 + subtleWave * math.sin(2 * a + phase);
      final px = center.dx + math.cos(a) * baseRadius * organic;
      final py = center.dy + math.sin(a) * baseRadius * organic;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _WhiteLiquidHaloPainter old) =>
      old.phase != phase ||
      old.morph != morph ||
      old.lookVector != lookVector ||
      old.dark != dark ||
      old.active != active ||
      old.pressed != pressed ||
      old.isSleeping != isSleeping ||
      old.featherTexture != featherTexture ||
      old.waterProgram != waterProgram;
}
