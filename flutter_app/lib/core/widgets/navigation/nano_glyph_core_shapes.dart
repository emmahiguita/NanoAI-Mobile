import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Trazadores vectoriales para glifos principales de navegación y acciones.
///
/// Qué hace: dibuja en [Canvas] los glifos `home`, `chat`, `models`,
/// `terminal`, `settings`, `automation`, `mic`, `arrowForward`, `search`,
/// `attachment`, `close`, `send`, `clock`, `rules`, `tuning` y `reply`.
/// Cómo funciona: usa coordenadas normalizadas (`w`, `h`) para escalar sin
/// pixelación a cualquier tamaño DP.
/// Por qué existe: mantiene `NanoGlyphPainter` compacto y modular (< 200 líneas).
class NanoGlyphCoreShapes {
  const NanoGlyphCoreShapes._();

  static void home(Canvas c, double w, double h, Paint stroke, Paint _) {
    final roof = Path()
      ..moveTo(w * .16, h * .46)
      ..lineTo(w * .50, h * .17)
      ..lineTo(w * .84, h * .46);
    c.drawPath(roof, stroke);
    final body = Path()
      ..moveTo(w * .25, h * .43)
      ..lineTo(w * .25, h * .82)
      ..lineTo(w * .75, h * .82)
      ..lineTo(w * .75, h * .43);
    c.drawPath(body, stroke);
    final door = Path()
      ..moveTo(w * .41, h * .82)
      ..lineTo(w * .41, h * .62)
      ..arcToPoint(Offset(w * .59, h * .62), radius: Radius.circular(w * .09))
      ..lineTo(w * .59, h * .82);
    c.drawPath(door, stroke);
  }

  static void chat(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .14, h * .18, w * .72, h * .52),
        Radius.circular(w * .18),
      ),
      stroke,
    );
    final tail = Path()
      ..moveTo(w * .33, h * .70)
      ..lineTo(w * .25, h * .85)
      ..lineTo(w * .45, h * .70);
    c.drawPath(tail, stroke);
    final dotY = h * .44;
    c.drawCircle(Offset(w * .36, dotY), w * .04, fill);
    c.drawCircle(Offset(w * .50, dotY), w * .04, fill);
    c.drawCircle(Offset(w * .64, dotY), w * .04, fill);
  }

  static void models(Canvas c, double w, double h, Paint stroke, Paint _) {
    Path layer(double cy) => Path()
      ..moveTo(w * .50, cy - h * .105)
      ..lineTo(w * .82, cy)
      ..lineTo(w * .50, cy + h * .105)
      ..lineTo(w * .18, cy)
      ..close();
    c.drawPath(layer(h * .28), stroke);
    c.drawPath(layer(h * .50), stroke);
    c.drawPath(layer(h * .72), stroke);
  }

  static void terminal(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .13, h * .19, w * .74, h * .62),
        Radius.circular(w * .16),
      ),
      stroke,
    );
    final chevron = Path()
      ..moveTo(w * .29, h * .39)
      ..lineTo(w * .42, h * .50)
      ..lineTo(w * .29, h * .61);
    c.drawPath(chevron, stroke);
    c.drawLine(Offset(w * .49, h * .61), Offset(w * .68, h * .61), stroke);
  }

  static void settings(Canvas c, double w, double h, Paint stroke, Paint fill) {
    final center = Offset(w * .5, h * .5);
    c.drawCircle(center, w * .18, stroke);
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      c.drawLine(
        Offset(center.dx + math.cos(a) * w * .28, center.dy + math.sin(a) * h * .28),
        Offset(center.dx + math.cos(a) * w * .39, center.dy + math.sin(a) * h * .39),
        stroke,
      );
    }
    c.drawCircle(center, w * .06, fill);
  }

  static void automation(Canvas c, double w, double h, Paint stroke, Paint fill) {
    final center = Offset(w * .50, h * .51);
    c.drawCircle(center, w * .21, stroke);
    final ringRect = Rect.fromCenter(center: center, width: w * .78, height: h * .34);
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(-0.64);
    c.translate(-center.dx, -center.dy);
    c.drawOval(ringRect, stroke);
    c.restore();
    c.drawCircle(Offset(w * .73, h * .23), w * .04, fill);
  }

  static void mic(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .37, h * .17, w * .26, h * .45),
        Radius.circular(w * .13),
      ),
      stroke,
    );
    final arc = Path()
      ..moveTo(w * .25, h * .49)
      ..quadraticBezierTo(w * .27, h * .74, w * .50, h * .75)
      ..quadraticBezierTo(w * .73, h * .74, w * .75, h * .49);
    c.drawPath(arc, stroke);
    c.drawLine(Offset(w * .50, h * .75), Offset(w * .50, h * .88), stroke);
    c.drawLine(Offset(w * .36, h * .88), Offset(w * .64, h * .88), stroke);
  }

  static void arrowForward(Canvas c, double w, double h, Paint stroke, Paint _) {
    final path = Path()
      ..moveTo(w * .25, h * .50)
      ..lineTo(w * .72, h * .50)
      ..moveTo(w * .52, h * .31)
      ..lineTo(w * .73, h * .50)
      ..lineTo(w * .52, h * .69);
    c.drawPath(path, stroke);
  }

  static void search(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawCircle(Offset(w * .42, h * .42), w * .24, stroke);
    c.drawLine(Offset(w * .60, h * .60), Offset(w * .82, h * .82), stroke);
  }

  static void attachment(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .65, h * .38)
      ..lineTo(w * .40, h * .63)
      ..arcToPoint(Offset(w * .28, h * .63), radius: Radius.circular(w * .08), clockwise: false)
      ..arcToPoint(Offset(w * .28, h * .51), radius: Radius.circular(w * .08), clockwise: false)
      ..lineTo(w * .56, h * .23)
      ..arcToPoint(Offset(w * .74, h * .23), radius: Radius.circular(w * .12))
      ..arcToPoint(Offset(w * .74, h * .41), radius: Radius.circular(w * .12))
      ..lineTo(w * .46, h * .69)
      ..arcToPoint(Offset(w * .28, h * .69), radius: Radius.circular(w * .12), clockwise: false)
      ..arcToPoint(Offset(w * .20, h * .51), radius: Radius.circular(w * .16), clockwise: false)
      ..lineTo(w * .20, h * .45);
    c.drawPath(p, stroke);
  }

  static void close(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawLine(Offset(w * .28, h * .28), Offset(w * .72, h * .72), stroke);
    c.drawLine(Offset(w * .72, h * .28), Offset(w * .28, h * .72), stroke);
  }

  static void send(Canvas c, double w, double h, Paint stroke, Paint _) {
    final p = Path()
      ..moveTo(w * .50, h * .20)
      ..lineTo(w * .22, h * .48)
      ..moveTo(w * .50, h * .20)
      ..lineTo(w * .78, h * .48)
      ..moveTo(w * .50, h * .20)
      ..lineTo(w * .50, h * .80);
    c.drawPath(p, stroke);
  }

  static void clock(Canvas c, double w, double h, Paint stroke, Paint _) {
    c.drawCircle(Offset(w * .50, h * .50), w * .34, stroke);
    c.drawLine(Offset(w * .50, h * .50), Offset(w * .50, h * .28), stroke);
    c.drawLine(Offset(w * .50, h * .50), Offset(w * .68, h * .50), stroke);
  }

  static void rules(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawLine(Offset(w * .20, h * .36), Offset(w * .80, h * .36), stroke);
    c.drawCircle(Offset(w * .40, h * .36), w * .07, fill);
    c.drawLine(Offset(w * .20, h * .64), Offset(w * .80, h * .64), stroke);
    c.drawCircle(Offset(w * .62, h * .64), w * .07, fill);
  }

  static void tuning(Canvas c, double w, double h, Paint stroke, Paint fill) {
    c.drawLine(Offset(w * .32, h * .20), Offset(w * .32, h * .80), stroke);
    c.drawCircle(Offset(w * .32, h * .42), w * .07, fill);
    c.drawLine(Offset(w * .68, h * .20), Offset(w * .68, h * .80), stroke);
    c.drawCircle(Offset(w * .68, h * .58), w * .07, fill);
  }
}
