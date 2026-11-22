import 'package:flutter/material.dart';

import 'nano_glyph_core_shapes.dart';
import 'nano_glyph_status_shapes.dart';
import 'nano_glyph_system_shapes.dart';
import 'nano_glyph_types.dart';

typedef _GlyphShapeDrawer =
    void Function(Canvas c, double w, double h, Paint stroke, Paint fill);

/// Glifo vectorial independiente renderizado sobre Canvas de alta precisión.
///
/// Qué hace: renderiza cualquier [NanoGlyphType] con ancho de trazo y halo
/// neón opcional cuando está activo.
/// Cómo funciona: enruta por tabla estática hacia [NanoGlyphCoreShapes] o
/// [NanoGlyphSystemShapes] evitando `switch` extensos y reutilizando `Paint`
/// preconfigurados por instancia del painter.
class NanoGlyph extends StatelessWidget {
  const NanoGlyph({
    super.key,
    required this.type,
    required this.color,
    this.size = 24,
    this.strokeWidth = 1.85,
    this.glow = false,
  });

  final NanoGlyphType type;
  final Color color;
  final double size;
  final double strokeWidth;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _NanoGlyphPainter(type, color, strokeWidth, glow),
    );
  }
}

class _NanoGlyphPainter extends CustomPainter {
  _NanoGlyphPainter(this.type, this.color, this.sw, this.glow);

  final NanoGlyphType type;
  final Color color;
  final double sw;
  final bool glow;

  static const Map<NanoGlyphType, _GlyphShapeDrawer> _drawers = {
    NanoGlyphType.home: NanoGlyphCoreShapes.home,
    NanoGlyphType.chat: NanoGlyphCoreShapes.chat,
    NanoGlyphType.models: NanoGlyphCoreShapes.models,
    NanoGlyphType.terminal: NanoGlyphCoreShapes.terminal,
    NanoGlyphType.settings: NanoGlyphCoreShapes.settings,
    NanoGlyphType.automation: NanoGlyphCoreShapes.automation,
    NanoGlyphType.microphone: NanoGlyphCoreShapes.mic,
    NanoGlyphType.arrowForward: NanoGlyphCoreShapes.arrowForward,
    NanoGlyphType.search: NanoGlyphCoreShapes.search,
    NanoGlyphType.attachment: NanoGlyphCoreShapes.attachment,
    NanoGlyphType.close: NanoGlyphCoreShapes.close,
    NanoGlyphType.send: NanoGlyphCoreShapes.send,
    NanoGlyphType.clock: NanoGlyphCoreShapes.clock,
    NanoGlyphType.rules: NanoGlyphCoreShapes.rules,
    NanoGlyphType.tuning: NanoGlyphCoreShapes.tuning,
    NanoGlyphType.reply: NanoGlyphStatusShapes.reply,
    NanoGlyphType.bluetooth: NanoGlyphSystemShapes.bluetooth,
    NanoGlyphType.browser: NanoGlyphSystemShapes.browser,
    NanoGlyphType.linux: NanoGlyphSystemShapes.linux,
    NanoGlyphType.notification: NanoGlyphSystemShapes.notification,
    NanoGlyphType.files: NanoGlyphSystemShapes.files,
    NanoGlyphType.back: NanoGlyphStatusShapes.back,
    NanoGlyphType.chevronDown: NanoGlyphStatusShapes.chevronDown,
    NanoGlyphType.chevronUp: NanoGlyphStatusShapes.chevronUp,
    NanoGlyphType.statusOk: NanoGlyphStatusShapes.statusOk,
    NanoGlyphType.statusWarning: NanoGlyphStatusShapes.statusWarning,
    NanoGlyphType.statusError: NanoGlyphStatusShapes.statusError,
    NanoGlyphType.security: NanoGlyphStatusShapes.security,
    NanoGlyphType.voice: NanoGlyphSystemShapes.voice,
    NanoGlyphType.memory: NanoGlyphSystemShapes.memory,
    NanoGlyphType.cpu: NanoGlyphSystemShapes.cpu,
    NanoGlyphType.vision: NanoGlyphSystemShapes.vision,
    NanoGlyphType.assistant: NanoGlyphSystemShapes.assistant,
    NanoGlyphType.code: NanoGlyphSystemShapes.code,
    NanoGlyphType.audioSplit: NanoGlyphSystemShapes.audioSplit,
  };

  late final Paint _strokePaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = sw
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  late final Paint _fillPaint = Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  late final Paint _glowOuter = Paint()
    ..color = color.withValues(alpha: 0.38)
    ..style = PaintingStyle.stroke
    ..strokeWidth = sw + 3.2
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  late final Paint _glowInner = Paint()
    ..color = color.withValues(alpha: 0.65)
    ..style = PaintingStyle.stroke
    ..strokeWidth = sw + 1.4
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas c, Size s) {
    final drawer = _drawers[type];
    if (drawer == null) return;
    if (glow) {
      drawer(c, s.width, s.height, _glowOuter, _fillPaint);
      drawer(c, s.width, s.height, _glowInner, _fillPaint);
    }
    drawer(c, s.width, s.height, _strokePaint, _fillPaint);
  }

  @override
  bool shouldRepaint(covariant _NanoGlyphPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.sw != sw ||
      oldDelegate.glow != glow;
}
