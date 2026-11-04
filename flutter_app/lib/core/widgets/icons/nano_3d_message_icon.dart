// nano_3d_message_icon.dart — Icono 3D profesional y volumétrico de mensajería (verde).
//
// QUÉ HACE:
// Renderiza un icono de globo de mensaje en 3D con volumen esférico, iluminación
// direccional estilo Apple Liquid Glass, reflejo especular brillante y líneas de texto en bajorrelieve.
//
// CÓMO FUNCIONA:
// - Construye la geometría del globo con cola inferior mediante curvas Bézier fluidas.
// - Aplica sombreado multicapa: resplandor verde esmeralda, sombra de contacto profunda,
//   gradiente radial volumétrico (menta a esmeralda profundo) y brillo especular superior.
// - Dibuja glifos de conversación con relieve óptico para acabado tridimensional.
//
// POR QUÉ:
// Proporciona el distintivo 3D profesional verde solicitado por el usuario (< 150 líneas, SOLID).
library;

import 'package:flutter/material.dart';

class Nano3dMessageIcon extends StatelessWidget {
  const Nano3dMessageIcon({
    super.key,
    this.size = 24.0,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: _Nano3dMessagePainter(),
      ),
    );
  }
}

class _Nano3dMessagePainter extends CustomPainter {
  const _Nano3dMessagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final left = w * 0.10;
    final top = h * 0.10;
    final right = w * 0.90;
    final bottom = h * 0.74;
    final r = w * 0.24;

    // 1. Trayectoria unificada del globo con cola en esquina inferior izquierda
    final bubblePath = Path()
      ..moveTo(left + r, top)
      ..lineTo(right - r, top)
      ..arcToPoint(Offset(right, top + r), radius: Radius.circular(r))
      ..lineTo(right, bottom - r)
      ..arcToPoint(Offset(right - r, bottom), radius: Radius.circular(r))
      ..lineTo(left + w * 0.35, bottom)
      ..lineTo(left + w * 0.03, h * 0.92)
      ..quadraticBezierTo(left + w * 0.14, bottom, left + r, bottom)
      ..arcToPoint(Offset(left, bottom - r), radius: Radius.circular(r))
      ..lineTo(left, top + r)
      ..arcToPoint(Offset(left + r, top), radius: Radius.circular(r))
      ..close();

    // 2. Resplandor periférico esmeralda volumétrico
    final glowPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.42)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.16);
    canvas.drawPath(bubblePath.shift(Offset(0, h * 0.06)), glowPaint);

    // 3. Sombra de contacto inferior
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.26)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.09);
    canvas.drawPath(bubblePath.shift(Offset(0, h * 0.08)), shadowPaint);

    // 4. Cuerpo volumétrico 3D (gradiente radial con luz frontal superior izquierda)
    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.42),
        radius: 0.95,
        colors: [
          Color(0xFF4ADE80), // Menta brillante
          Color(0xFF22C55E), // Verde WhatsApp vibrante
          Color(0xFF10B981), // Esmeralda central
          Color(0xFF047857), // Tono sombra
          Color(0xFF064E3B), // Borde profundo
        ],
        stops: [0.0, 0.22, 0.55, 0.85, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bubblePath, bodyPaint);

    // 5. Reflejo especular superior curvado (acabado vidrio líquido 3D)
    canvas.save();
    canvas.clipPath(bubblePath);
    final glossRect = Rect.fromLTWH(
      left + r * 0.2,
      top + h * 0.02,
      (right - left) * 0.85,
      (bottom - top) * 0.40,
    );
    final glossPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.65),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(glossRect);
    canvas.drawOval(glossRect, glossPaint);
    canvas.restore();

    // 6. Bisel perimetral superior (iluminación de borde 3D)
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.038
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.55),
          const Color(0xFF10B981).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.65],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bubblePath, rimPaint);

    // 7. Líneas de chat en relieve blanco con sombra de profundidad
    final linePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = h * 0.085
      ..strokeCap = StrokeCap.round;

    final lineShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..strokeWidth = h * 0.085
      ..strokeCap = StrokeCap.round;

    final y1 = top + (bottom - top) * 0.38;
    final y2 = top + (bottom - top) * 0.62;
    final x1 = left + w * 0.22;
    final x2Top = right - w * 0.22;
    final x2Bottom = left + w * 0.50;

    // Sombra sutil de las líneas
    canvas.drawLine(Offset(x1, y1 + 1), Offset(x2Top, y1 + 1), lineShadowPaint);
    canvas.drawLine(Offset(x1, y2 + 1), Offset(x2Bottom, y2 + 1), lineShadowPaint);

    // Líneas blancas nítidas
    canvas.drawLine(Offset(x1, y1), Offset(x2Top, y1), linePaint);
    canvas.drawLine(Offset(x1, y2), Offset(x2Bottom, y2), linePaint);
  }

  @override
  bool shouldRepaint(covariant _Nano3dMessagePainter oldDelegate) => false;
}
