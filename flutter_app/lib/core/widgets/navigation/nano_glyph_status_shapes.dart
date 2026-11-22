import 'package:flutter/material.dart';

/// Trazadores vectoriales para glifos de navegación direccional, seguridad y estado.
///
/// Qué hace: dibuja `back`, `chevronDown`, `chevronUp`, `reply`, `statusOk`,
/// `statusWarning`, `statusError` y `security` en [Canvas].
/// Por qué existe: mantiene `NanoGlyphCoreShapes` y `NanoGlyphSystemShapes`
/// estrictamente debajo de 200 líneas sin comprimir código.
class NanoGlyphStatusShapes {
  const NanoGlyphStatusShapes._();

  static void back(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .72, h * .50)
      ..lineTo(w * .25, h * .50)
      ..moveTo(w * .46, h * .31)
      ..lineTo(w * .25, h * .50)
      ..lineTo(w * .46, h * .69);
    c.drawPath(p, stroke);
  }

  static void chevronDown(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()..moveTo(w * .28, h * .40)..lineTo(w * .50, h * .62)..lineTo(w * .72, h * .40);
    c.drawPath(p, stroke);
  }

  static void chevronUp(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()..moveTo(w * .28, h * .60)..lineTo(w * .50, h * .38)..lineTo(w * .72, h * .60);
    c.drawPath(p, stroke);
  }

  static void reply(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .38, h * .30)
      ..lineTo(w * .20, h * .48)
      ..lineTo(w * .38, h * .66)
      ..moveTo(w * .20, h * .48)
      ..lineTo(w * .58, h * .48)
      ..arcToPoint(Offset(w * .78, h * .68), radius: Radius.circular(w * .20));
    c.drawPath(p, stroke);
  }

  static void statusOk(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawCircle(Offset(w * .50, h * .50), w * .34, stroke);
    final p = Path()..moveTo(w * .34, h * .50)..lineTo(w * .46, h * .62)..lineTo(w * .66, h * .38);
    c.drawPath(p, stroke);
  }

  static void statusWarning(Canvas c, double w, double h, Paint stroke, Paint fill) {
    final p = Path()..moveTo(w * .50, h * .18)..lineTo(w * .82, h * .78)..lineTo(w * .18, h * .78)..close();
    c.drawPath(p, stroke);
    c.drawLine(Offset(w * .50, h * .40), Offset(w * .50, h * .58), stroke);
    c.drawCircle(Offset(w * .50, h * .68), w * .035, fill);
  }

  static void statusError(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawCircle(Offset(w * .50, h * .50), w * .34, stroke);
    c.drawLine(Offset(w * .36, h * .36), Offset(w * .64, h * .64), stroke);
    c.drawLine(Offset(w * .64, h * .36), Offset(w * .36, h * .64), stroke);
  }

  static void security(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .50, h * .16)
      ..lineTo(w * .78, h * .26)
      ..lineTo(w * .78, h * .52)
      ..quadraticBezierTo(w * .76, h * .74, w * .50, h * .84)
      ..quadraticBezierTo(w * .24, h * .74, w * .24, h * .52)
      ..lineTo(w * .24, h * .26)
      ..close();
    c.drawPath(p, stroke);
  }
}
