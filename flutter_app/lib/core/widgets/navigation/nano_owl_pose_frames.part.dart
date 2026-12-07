part of 'nano_navigation_owl_face.dart';

const _nanoIdleGazePattern = [
  Offset(0.0, 0.0),
  Offset(0.0, 0.0),
  Offset(-0.34, -0.08),
  Offset(0.0, 0.0),
  Offset(0.0, 0.0),
  Offset(0.32, -0.10),
  Offset(0.0, 0.0),
  Offset(0.0, 0.0),
  Offset(-0.26, 0.14),
  Offset(0.0, 0.0),
];

ui.Image? _sharedFeatherTexture;
Future<ui.Image?>? _featherTextureLoader;
ui.FragmentProgram? _sharedLiquidWaterProgram;
ui.FragmentShader? _sharedLiquidWaterShader;
Future<ui.FragmentProgram?>? _liquidWaterLoader;

/// Decodifica una sola textura compartida escalada a 256 px (0.25 MB en vez de 4 MB RGBA).
Future<ui.Image?> _loadSharedFeatherTexture() =>
    _featherTextureLoader ??= () async {
      try {
        final data = await rootBundle.load(
          NanoLivingPoseCatalog.featherBodyTexture,
        );
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: 256);
        final frame = await codec.getNextFrame();
        codec.dispose();
        return _sharedFeatherTexture = frame.image;
      } catch (_) {
        return null;
      }
    }();

/// Compila una sola vez el FragmentProgram y reutiliza su FragmentShader para
/// evitar crear y destruir handles nativos de GPU en cada cuadro (60 FPS).
Future<ui.FragmentProgram?> _loadSharedLiquidWaterProgram() =>
    _liquidWaterLoader ??= () async {
      try {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/nano_owl_liquid_water.frag',
        );
        _sharedLiquidWaterProgram = program;
        _sharedLiquidWaterShader ??= program.fragmentShader();
        return program;
      } catch (_) {
        return null;
      }
    }();

/// Agrupa escalas de vuelo cercanas para no decodificar una imagen por cada cuadro.
int _owlCacheWidth(BuildContext context, double size) {
  final px = size * MediaQuery.devicePixelRatioOf(context) * 2;
  return (px / 64).ceil().clamp(2, 12) * 64;
}

/// Interpola micro-miradas serenas cada 4.2 s con mayoría de tiempo en el centro.
Offset _idleOwlLook(double seconds) {
  final step = seconds / 4.2;
  final index = step.floor() % _nanoIdleGazePattern.length;
  final next = (index + 1) % _nanoIdleGazePattern.length;
  final t = Curves.easeInOutCubic.transform(((step % 1) * 3.2).clamp(0.0, 1.0));
  return Offset.lerp(
    _nanoIdleGazePattern[index],
    _nanoIdleGazePattern[next],
    t,
  )!;
}

/// Parpadeo orgánico con cadencia variable (3.1 s / 4.7 s / 2.6 s / 5.2 s)
/// en lugar de un intervalo mecánico fijo.
double _owlBlink(double seconds) {
  const cycle = 15.6;
  const triggers = [2.9, 7.6, 10.2, 15.35];
  final t = seconds % cycle;
  for (final start in triggers) {
    final dt = t - start;
    if (dt > 0 && dt < .23) {
      if (dt < .08) return Curves.easeIn.transform(dt / .08);
      return 1 - Curves.easeOut.transform(((dt - .08) / .15).clamp(0.0, 1.0));
    }
  }
  return 0.0;
}

/// Curva respiratoria asimétrica continua de 4.8 s:
/// inhalación 1.6 s → pausa superior 0.3 s → exhalación 2.2 s → pausa inferior 0.7 s.
double _owlSleepBreath(double seconds) {
  final t = seconds % 4.8;
  if (t < 1.6) return Curves.easeInOutSine.transform(t / 1.6);
  if (t < 1.9) return 1.0;
  if (t < 4.1) return 1.0 - Curves.easeInOutCubic.transform((t - 1.9) / 2.2);
  return 0.0;
}

/// El rostro 8K conserva geometría ocular 100% real sin doble perspectiva 3D.
class _OwlPortrait extends StatelessWidget {
  const _OwlPortrait({
    required this.pose,
    required this.size,
    required this.cacheWidth,
    required this.reduced,
    required this.look,
    required this.phase,
    required this.blink,
  });

  final String pose;
  final double size, phase, blink;
  final int cacheWidth;
  final bool reduced;
  final Offset look;

  /// Conserva la textura facial a tamaño pleno con balanceo natural sutil
  /// (cero perspectiva trapezoidal sobre ojos) y fundido perimetral limpio.
  @override
  Widget build(BuildContext context) {
    final sway = reduced ? 0.0 : 0.014 * math.sin(phase) + look.dx * 0.028;
    return Transform.rotate(
      angle: sway,
      child: ShaderMask(
        shaderCallback: (bounds) => const RadialGradient(
          colors: [Colors.white, Colors.white, Colors.transparent],
          // Fundido gradual que oculta el borde sombreado del retrato y lo une a la luz blanca.
          stops: [0.0, .68, .92],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: _OwlPoseImage(
          pose: pose,
          size: size,
          cacheWidth: cacheWidth,
          reduced: reduced,
          blink: blink,
          look: look,
        ),
      ),
    );
  }
}
