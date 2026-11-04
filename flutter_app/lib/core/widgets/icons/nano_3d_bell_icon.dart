// nano_3d_bell_icon.dart — Icono 3D profesional y volumétrico de campanita (amarillo / dorado).
//
// QUÉ HACE:
// Renderiza un icono de campana de notificación en 3D con volumen de metal pulido,
// iluminación especular, argolla superior, badajo esférico y destello dorado Liquid Glass.
//
// CÓMO FUNCIONA:
// - Dibuja el asa/argolla superior, cuerpo cónico abocinado y badajo con curvas Bézier.
// - Aplica sombreado con gradiente áureo multicapa: oro pálido brillante en el punto focal,
//   ámbar cálido en el centro, bronce profundo en sombra, resplandor dorado y reflejo vítreo.
// - Proyecta borde biselado e iluminación perimetral para máxima tangibilidad física.
//
// POR QUÉ:
// Proporciona el icono de campanita 3D profesional amarillo solicitado por el usuario (< 150 líneas).
library;

import 'package:flutter/material.dart';

class Nano3dBellIcon extends StatelessWidget {
  const Nano3dBellIcon({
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
        painter: _Nano3dBellPainter(),
      ),
    );
  }
}

class _Nano3dBellPainter extends CustomPainter {
  const _Nano3dBellPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // 1. Argolla superior (bucle de sujeción 3D)
    final ringCenter = Offset(cx, h * 0.15);
    final ringOuterRadius = w * 0.11;
    final ringInnerRadius = w * 0.055;

    final ringPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFEF08A), // Brillo áureo
          Color(0xFFF59E0B), // Ámbar
          Color(0xFFB45309), // Bronce sombreado
        ],
      ).createShader(Rect.fromCircle(center: ringCenter, radius: ringOuterRadius));

    final ringPath = Path()
      ..addOval(Rect.fromCircle(center: ringCenter, radius: ringOuterRadius))
      ..addOval(Rect.fromCircle(center: ringCenter, radius: ringInnerRadius))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(ringPath, ringPaint);

    // 2. Badajo esférico inferior (clapper)
    final clapperCenter = Offset(cx, h * 0.77);
    final clapperRadius = w * 0.095;
    final clapperPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.40),
        radius: 0.90,
        colors: [
          Color(0xFFFDE047),
          Color(0xFFF59E0B),
          Color(0xFF78350F),
        ],
      ).createShader(Rect.fromCircle(center: clapperCenter, radius: clapperRadius));
    canvas.drawCircle(clapperCenter, clapperRadius, clapperPaint);

    // 3. Geometría del cuerpo de la campana
    final topY = h * 0.22;
    final waistY = h * 0.44;
    final flareY = h * 0.69;
    final bottomCurveY = h * 0.73;

    final leftWaist = cx - w * 0.16;
    final rightWaist = cx + w * 0.16;
    final leftFlare = cx - w * 0.38;
    final rightFlare = cx + w * 0.38;

    final bellPath = Path()
      ..moveTo(cx - w * 0.14, topY + h * 0.03)
      ..quadraticBezierTo(cx, topY - h * 0.02, cx + w * 0.14, topY + h * 0.03)
      ..cubicTo(rightWaist, waistY, cx + w * 0.28, flareY - h * 0.07, rightFlare, flareY)
      ..quadraticBezierTo(cx, bottomCurveY, leftFlare, flareY)
      ..cubicTo(cx - w * 0.28, flareY - h * 0.07, leftWaist, waistY, cx - w * 0.14, topY + h * 0.03)
      ..close();

    // 4. Resplandor periférico amarillo/ámbar volumétrico
    final glowPaint = Paint()
      ..color = const Color(0xFFF59E0B).withValues(alpha: 0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.16);
    canvas.drawPath(bellPath.shift(Offset(0, h * 0.05)), glowPaint);

    // 5. Sombra de caída inferior
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.26)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.09);
    canvas.drawPath(bellPath.shift(Offset(0, h * 0.07)), shadowPaint);

    // 6. Volumetría 3D del cuerpo de campana (oro líquido pulido)
    final bellBodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.32, -0.40),
        radius: 0.95,
        colors: [
          Color(0xFFFEF08A), // Amarillo pálido luminoso
          Color(0xFFFDE047), // Amarillo oro vibrante
          Color(0xFFF59E0B), // Ámbar dorado
          Color(0xFFD97706), // Ámbar profundo
          Color(0xFF92400E), // Bronce sombreado
        ],
        stops: [0.0, 0.20, 0.48, 0.78, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bellPath, bellBodyPaint);

    // 7. Reflejo especular lateral (destello metálico 3D)
    canvas.save();
    canvas.clipPath(bellPath);
    final glossPath = Path()
      ..moveTo(cx - w * 0.22, topY)
      ..quadraticBezierTo(cx - w * 0.08, waistY, cx - w * 0.18, flareY)
      ..lineTo(cx - w * 0.32, flareY)
      ..quadraticBezierTo(cx - w * 0.22, waistY, cx - w * 0.26, topY)
      ..close();

    final glossPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.65),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(glossPath, glossPaint);
    canvas.restore();

    // 8. Reborde o labio inferior volumétrico
    final lipRect = Rect.fromCenter(
      center: Offset(cx, flareY + h * 0.01),
      width: w * 0.78,
      height: h * 0.08,
    );
    final lipRRect = RRect.fromRectAndRadius(lipRect, Radius.circular(h * 0.04));
    final lipPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFFBEB), // Destello blanco/dorado
          Color(0xFFF59E0B), // Dorado
          Color(0xFFB45309), // Sombra
        ],
      ).createShader(lipRect);
    canvas.drawRRect(lipRRect, lipPaint);

    // 9. Bisel superior con luz de contorno
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.038
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.60),
          const Color(0xFFF59E0B).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.60],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bellPath, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _Nano3dBellPainter oldDelegate) => false;
}
