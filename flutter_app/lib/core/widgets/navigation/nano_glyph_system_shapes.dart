import 'package:flutter/material.dart';

/// Trazadores vectoriales para glifos de sistema, hardware y estado.
///
/// Qué hace: dibuja en [Canvas] los glifos `bluetooth`, `browser`, `linux`,
/// `notification`, `files`, `back`, `chevronDown`, `chevronUp`, `statusOk`,
/// `statusWarning`, `statusError`, `security`, `voice`, `memory`, `cpu`,
/// `vision`, `assistant`, `code` y `audioSplit`.
/// Cómo funciona: utiliza geometría proporcional al área (`w`, `h`) para
/// conservar nitidez en cualquier densidad de pantalla.
/// Por qué existe: separa el segundo grupo de formas de `NanoGlyphPainter`.
class NanoGlyphSystemShapes {
  const NanoGlyphSystemShapes._();

  static void bluetooth(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .32, h * .34)
      ..lineTo(w * .68, h * .68)
      ..lineTo(w * .50, h * .86)
      ..lineTo(w * .50, h * .14)
      ..lineTo(w * .68, h * .32)
      ..lineTo(w * .32, h * .66);
    c.drawPath(p, stroke);
  }

  static void browser(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .16, h * .20, w * .68, h * .60),
        Radius.circular(w * .14),
      ),
      stroke,
    );
    c.drawLine(Offset(w * .16, h * .38), Offset(w * .84, h * .38), stroke);
    c.drawCircle(Offset(w * .28, h * .29), w * .035, fill);
    c.drawCircle(Offset(w * .38, h * .29), w * .035, fill);
  }

  static void linux(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .18, h * .18, w * .64, h * .64),
        Radius.circular(w * .16),
      ),
      stroke,
    );
    final p = Path()
      ..moveTo(w * .32, h * .40)
      ..lineTo(w * .44, h * .50)
      ..lineTo(w * .32, h * .60);
    c.drawPath(p, stroke);
    c.drawLine(Offset(w * .52, h * .60), Offset(w * .68, h * .60), stroke);
  }

  static void notification(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .28, h * .66)
      ..lineTo(w * .72, h * .66)
      ..lineTo(w * .68, h * .42)
      ..arcToPoint(Offset(w * .32, h * .42), radius: Radius.circular(w * .18))
      ..close();
    c.drawPath(p, stroke);
    c.drawArc(
      Rect.fromCenter(center: Offset(w * .50, h * .68), width: w * .20, height: h * .16),
      0,
      3.14159,
      false,
      stroke,
    );
  }

  static void files(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .24, h * .18)
      ..lineTo(w * .56, h * .18)
      ..lineTo(w * .76, h * .38)
      ..lineTo(w * .76, h * .82)
      ..lineTo(w * .24, h * .82)
      ..close()
      ..moveTo(w * .56, h * .18)
      ..lineTo(w * .56, h * .38)
      ..lineTo(w * .76, h * .38);
    c.drawPath(p, stroke);
  }

  static void voice(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .24, h * .40)..lineTo(w * .38, h * .40)..lineTo(w * .52, h * .28)
      ..lineTo(w * .52, h * .72)..lineTo(w * .38, h * .60)..lineTo(w * .24, h * .60)..close();
    c.drawPath(p, stroke);
    c.drawArc(Rect.fromCenter(center: Offset(w * .48, h * .50), width: w * .32, height: h * .36), -0.9, 1.8, false, stroke);
    c.drawArc(Rect.fromCenter(center: Offset(w * .48, h * .50), width: w * .52, height: h * .56), -0.9, 1.8, false, stroke);
  }

  static void memory(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .26, h * .26, w * .48, h * .48), Radius.circular(w * .10)), stroke);
    for (double i = 0.38; i <= 0.62; i += 0.12) {
      c.drawLine(Offset(w * i, h * .14), Offset(w * i, h * .26), stroke);
      c.drawLine(Offset(w * i, h * .74), Offset(w * i, h * .86), stroke);
      c.drawLine(Offset(w * .14, h * i), Offset(w * .26, h * i), stroke);
      c.drawLine(Offset(w * .74, h * i), Offset(w * .86, h * i), stroke);
    }
  }

  static void cpu(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .24, h * .24, w * .52, h * .52), Radius.circular(w * .12)), stroke);
    c.drawRect(Rect.fromLTWH(w * .40, h * .40, w * .20, h * .20), fill);
    for (double i = 0.36; i <= 0.64; i += 0.14) {
      c.drawLine(Offset(w * i, h * .12), Offset(w * i, h * .24), stroke);
      c.drawLine(Offset(w * i, h * .76), Offset(w * i, h * .88), stroke);
      c.drawLine(Offset(w * .12, h * i), Offset(w * .24, h * i), stroke);
      c.drawLine(Offset(w * .76, h * i), Offset(w * .88, h * i), stroke);
    }
  }

  static void vision(Canvas c, double w, double h, Paint stroke, Paint _) {
    final eye = Path()
      ..moveTo(w * .14, h * .50)
      ..quadraticBezierTo(w * .50, h * .16, w * .86, h * .50)
      ..quadraticBezierTo(w * .50, h * .84, w * .14, h * .50)
      ..close();
    c.drawPath(eye, stroke);
    c.drawCircle(Offset(w * .50, h * .50), w * .13, stroke);
  }

  static void assistant(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawCircle(Offset(w * .36, h * .46), w * .14, stroke);
    c.drawCircle(Offset(w * .64, h * .46), w * .14, stroke);
    c.drawCircle(Offset(w * .36, h * .46), w * .035, fill);
    c.drawCircle(Offset(w * .64, h * .46), w * .035, fill);
    c.drawLine(Offset(w * .32, h * .68), Offset(w * .50, h * .78), stroke);
    c.drawLine(Offset(w * .68, h * .68), Offset(w * .50, h * .78), stroke);
    c.drawOval(Rect.fromLTWH(w * .34, h * .18, w * .32, h * .08), stroke);
  }

  static void code(Canvas c, double w, double h, Paint stroke, Paint _) {
    final left = Path()..moveTo(w * .42, h * .28)..lineTo(w * .25, h * .50)..lineTo(w * .42, h * .72);
    final right = Path()..moveTo(w * .58, h * .28)..lineTo(w * .75, h * .50)..lineTo(w * .58, h * .72);
    c.drawPath(left, stroke);
    c.drawPath(right, stroke);
    c.drawLine(Offset(w * .54, h * .24), Offset(w * .46, h * .76), stroke);
  }

  static void audioSplit(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawLine(Offset(w * .5, h * .16), Offset(w * .5, h * .84), stroke);
    final left = Path()..moveTo(w * .40, h * .33)..lineTo(w * .31, h * .42)..lineTo(w * .31, h * .58)..lineTo(w * .40, h * .67);
    final right = Path()..moveTo(w * .60, h * .33)..lineTo(w * .69, h * .42)..lineTo(w * .69, h * .58)..lineTo(w * .60, h * .67);
    c.drawPath(left, stroke);
    c.drawPath(right, stroke);
    c.drawCircle(Offset(w * .22, h * .50), w * .07, stroke);
    c.drawCircle(Offset(w * .78, h * .50), w * .07, stroke);
  }
}
