// business_library_3d_stage.dart
//
// QUÉ HACE:
// Escenario 3D limpio y adaptable para inspeccionar documentos de la Biblioteca como Libro 3D.
//
// CÓMO FUNCIONA:
// - Cara A (`cos(yaw) >= 0`): muestra `Business3dFilePreview` en tamaño acotado real (sin
//   `Transform.scale` desbordado ni `GlassSurface` duplicado), con giro 360° inercial y brillo
//   especular dinámico. En horizontal/altura compacta cambia a fila (Libro a la izquierda, ficha
//   a la derecha) para evitar overflows.
// - Cara B (`cos(yaw) < 0`): rota `pi` radianes para evitar espejo y entrega todo el espacio
//   útil al lector o editor sin interceptar el scroll.
//
// POR QUÉ:
// Elimina marcos anidados, alturas inconsistentes y errores de layout en cualquier orientación (< 199 líneas).

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';
import 'business_3d_file_preview.dart';
import 'business_library_3d_controller.dart';

/// Escenario 3D con giro inercial 360°, inclinación y volteo limpio anverso/reverso.
class BusinessLibrary3dStage extends StatelessWidget {
  const BusinessLibrary3dStage({
    super.key,
    required this.document,
    required this.controller,
    required this.backContent,
    required this.onFlip,
  });

  final BusinessDocument document;
  final BusinessLibrary3dController controller;
  final Widget backContent;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isFront = controller.isFront;
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateX(controller.pitch)
          ..rotateY(controller.yaw);

        final card = Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: isFront
              ? _Front3dFace(
                  document: document,
                  isDark: isDark,
                  yaw: controller.yaw,
                  pitch: controller.pitch,
                  onFlip: onFlip,
                )
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(math.pi),
                  child: backContent,
                ),
        );

        if (!isFront) return card;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) => controller.onDragUpdate(d.delta),
          onPanEnd: (d) => controller.onDragEnd(
            d.velocity.pixelsPerSecond.dx,
            reducedMotion: reducedMotion,
          ),
          child: card,
        );
      },
    );
  }
}

class _Front3dFace extends StatelessWidget {
  const _Front3dFace({
    required this.document,
    required this.isDark,
    required this.yaw,
    required this.pitch,
    required this.onFlip,
  });

  final BusinessDocument document;
  final bool isDark;
  final double yaw, pitch;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final specX = (math.sin(yaw) * 0.45).clamp(-0.6, 0.6);
    final specY = (-math.sin(pitch) * 0.6).clamp(-0.5, 0.5);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Halo radial especular sutil que acompaña la rotación 3D.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(specX, specY - 0.12),
                radius: 0.95,
                colors: [
                  colors.primary.withValues(alpha: isDark ? 0.14 : 0.09),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxHeight < 320 && box.maxWidth > 340;
            final book = SizedBox(
              width: compact ? 104 : 132,
              height: compact ? 124 : 156,
              child: FittedBox(
                fit: BoxFit.contain,
                child: Business3dFilePreview(document: document, isDark: isDark),
              ),
            );
            final info = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              children: [
                Text(
                  document.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: compact ? TextAlign.start : TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Desliza para girar 360° · Toca para abrir',
                  textAlign: compact ? TextAlign.start : TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: onFlip,
                  icon: const Icon(Icons.auto_stories_rounded, size: 17),
                  label: const Text('Abrir documento'),
                ),
              ],
            );

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: compact
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [book, const SizedBox(width: 24), Flexible(child: info)],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [book, const SizedBox(height: 20), info],
                      ),
              ),
            );
          },
        ),
      ],
    );
  }
}
