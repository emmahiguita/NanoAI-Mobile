import 'package:flutter/material.dart';
import 'business_store_samples.dart';

/// Portada vectorial local para mostrar cada tipo de oferta sin cargar imágenes.
class BusinessStoreSampleCover extends StatelessWidget {
  const BusinessStoreSampleCover({super.key, required this.kind});
  final StoreSampleKind kind;

  /// Dibuja una portada escalable que mantiene contraste en ambos temas.
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kind.color, Color.lerp(kind.color, Colors.black, .52)!],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _CoverPattern(kind)),
          Center(
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: .35)),
              ),
              child: Icon(kind.icon, size: 30, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CoverPattern extends CustomPainter {
  const _CoverPattern(this.kind);
  final StoreSampleKind kind;

  /// Usa proporciones de la portada para sugerir una interfaz, placa o etiqueta.
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = Colors.white.withValues(alpha: .08);
    for (var i = 1; i < 12; i++) {
      final x = size.width * i / 12;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var i = 1; i < 7; i++) {
      final y = size.height * i / 7;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final outline = Paint()
      ..color = Colors.white.withValues(alpha: .3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    final isPhone = kind == StoreSampleKind.app;
    final frame = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * (isPhone ? .30 : .76),
      height: size.height * (isPhone ? .84 : .68),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame, const Radius.circular(12)),
      outline,
    );
    if (!isPhone) {
      final y = frame.top + frame.height * .18;
      canvas.drawLine(Offset(frame.left, y), Offset(frame.right, y), outline);
      for (var i = 1; i <= 3; i++) {
        canvas.drawCircle(
          Offset(frame.left + 7 * i, frame.top + frame.height * .09),
          1.4,
          outline,
        );
      }
    }
  }

  /// El patrón es estático y se repinta solo al cambiar de tipo.
  @override
  bool shouldRepaint(_CoverPattern oldDelegate) => oldDelegate.kind != kind;
}
