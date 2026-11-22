/// Fondo GPU acelerado con FragmentShader de estudio y repaint zero-rebuild.
///
/// Carga `shaders/mcp_neural_field.frag` de manera asíncrona y lee uniformes
/// directo vía [frameReader] cuando [repaint] notifica cada cuadro.
library;

import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Instantánea ligera de uniformes GPU leída sin reconstruir widgets.
class McpShaderFrame {
  const McpShaderFrame({
    required this.time,
    required this.energy,
    required this.focusUv,
    required this.shockUv,
    required this.shockProgress,
    required this.cameraTilt,
    required this.zoom,
  });

  final double time;
  final double energy;
  final Offset focusUv;
  final Offset shockUv;
  final double shockProgress;
  final Offset cameraTilt;
  final double zoom;
}

/// Lienzo del shader de campo neuronal acoplado a los colores activos de Nano.
class McpNeuralShaderBackdrop extends StatefulWidget {
  const McpNeuralShaderBackdrop({
    super.key,
    required this.size,
    required this.repaint,
    required this.frameReader,
    required this.accent,
    required this.secondary,
    required this.isDark,
    required this.reducedMotion,
  });

  final Size size;
  final Listenable? repaint;
  final McpShaderFrame Function() frameReader;
  final Color accent;
  final Color secondary;
  final bool isDark;
  final bool reducedMotion;

  @override
  State<McpNeuralShaderBackdrop> createState() =>
      _McpNeuralShaderBackdropState();
}

class _McpNeuralShaderBackdropState extends State<McpNeuralShaderBackdrop> {
  static const String _assetPath = 'shaders/mcp_neural_field.frag';

  ui.FragmentShader? _shader;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(_assetPath);
      if (_disposed || !mounted) return;
      final instance = program.fragmentShader();
      setState(() => _shader = instance);
    } on Object {
      // Fallback silencioso a campo estelar estático si no compila shaders.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = widget.reducedMotion ? null : _shader;
    return RepaintBoundary(
      child: CustomPaint(
        size: widget.size,
        painter: shader == null
            ? _FallbackFieldPainter(accent: widget.accent, isDark: widget.isDark)
            : _NeuralShaderPainter(
                repaint: widget.repaint,
                shader: shader,
                frameReader: widget.frameReader,
                accent: widget.accent,
                secondary: widget.secondary,
                isDark: widget.isDark,
              ),
      ),
    );
  }
}

class _NeuralShaderPainter extends CustomPainter {
  _NeuralShaderPainter({
    required super.repaint,
    required this.shader,
    required this.frameReader,
    required this.accent,
    required this.secondary,
    required this.isDark,
  });

  final ui.FragmentShader shader;
  final McpShaderFrame Function() frameReader;
  final Color accent;
  final Color secondary;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frameReader();
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, f.time)
      ..setFloat(3, f.energy.clamp(0.0, 1.0))
      ..setFloat(4, f.focusUv.dx.clamp(0.0, 1.0))
      ..setFloat(5, f.focusUv.dy.clamp(0.0, 1.0))
      ..setFloat(6, f.shockUv.dx.clamp(0.0, 1.0))
      ..setFloat(7, f.shockUv.dy.clamp(0.0, 1.0))
      ..setFloat(8, f.shockProgress.clamp(0.0, 1.0))
      ..setFloat(9, accent.r)
      ..setFloat(10, accent.g)
      ..setFloat(11, accent.b)
      ..setFloat(12, secondary.r)
      ..setFloat(13, secondary.g)
      ..setFloat(14, secondary.b)
      ..setFloat(15, isDark ? 1.0 : 0.0)
      ..setFloat(16, f.cameraTilt.dx.clamp(-1.0, 1.0))
      ..setFloat(17, f.cameraTilt.dy.clamp(-1.0, 1.0))
      ..setFloat(18, f.zoom.clamp(0.25, 6.0));

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _NeuralShaderPainter oldDelegate) =>
      oldDelegate.shader != shader ||
      oldDelegate.accent != accent ||
      oldDelegate.secondary != secondary ||
      oldDelegate.isDark != isDark ||
      oldDelegate.frameReader != frameReader;
}

class _FallbackFieldPainter extends CustomPainter {
  const _FallbackFieldPainter({required this.accent, required this.isDark});

  final Color accent;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    canvas.drawCircle(
      center,
      size.shortestSide * 0.34,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          size.shortestSide * 0.34,
          [
            accent.withValues(alpha: isDark ? 0.14 : 0.07),
            Colors.transparent,
          ],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _FallbackFieldPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.isDark != isDark;
}
