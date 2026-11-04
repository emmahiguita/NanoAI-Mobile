import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import '../../automation_visual_theme.dart';

/// Cámara del mapa: movimiento finito por interacción, sin actividad simulada.
class McpGraphViewport extends StatefulWidget {
  const McpGraphViewport({
    super.key,
    required this.canvasSize,
    required this.visual,
    required this.child,
  });
  final Size canvasSize;
  final AutomationVisualPalette visual;
  final Widget child;
  @override
  State<McpGraphViewport> createState() => _McpGraphViewportState();
}

class _McpGraphViewportState extends State<McpGraphViewport>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final AnimationController _motion;
  Animation<Matrix4>? _camera;
  Size? _viewport;

  /// Un solo controlador mueve la cámara y se detiene al terminar cada gesto.
  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(_tick);
  }

  /// Publica la interpolación en el visor sin reconstruir nodos ni conexiones.
  void _tick() {
    if (_camera != null) _transform.value = _camera!.value;
  }

  /// El modo reducido aplica la posición final sin interpolación.
  void _move(Matrix4 target) {
    _motion.stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      _transform.value = target;
      return;
    }
    _camera = Matrix4Tween(
      begin: Matrix4.copy(_transform.value),
      end: target,
    ).animate(_motion.drive(CurveTween(curve: Curves.easeOutCubic)));
    _motion.forward(from: 0);
  }

  /// Centra el nodo principal a escala legible; el resto se explora por arrastre.
  Matrix4 _home(Size size) => Matrix4.identity()
    ..setTranslationRaw(
      size.width / 2 - widget.canvasSize.width / 2 * 0.9,
      16,
      0,
    )
    ..multiply(Matrix4.diagonal3Values(0.9, 0.9, 1));

  /// El zoom conserva el centro visible y comparte los límites de los gestos.
  void _zoom(double factor) {
    final size = _viewport;
    if (size == null) return;
    final old = _transform.value.getMaxScaleOnAxis();
    final next = (old * factor).clamp(0.35, 2.5);
    final ratio = next / old;
    final t = _transform.value.getTranslation();
    _move(
      Matrix4.identity()
        ..setTranslationRaw(
          size.width / 2 + (t.x - size.width / 2) * ratio,
          size.height / 2 + (t.y - size.height / 2) * ratio,
          0,
        )
        ..multiply(Matrix4.diagonal3Values(next, next, 1)),
    );
  }

  /// Libera cámara y listener al abandonar esta rama del mapa.
  @override
  void dispose() {
    _motion.dispose();
    _transform.dispose();
    super.dispose();
  }

  /// El lienzo aislado permite panorámica y zoom con controles siempre visibles.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final size = bounds.biggest;
      if (_viewport != size) {
        _viewport = size;
        _motion.stop();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _viewport == size) _transform.value = _home(size);
        });
      }
      return ClipRect(
        child: Stack(
          children: [
            InteractiveViewer(
              transformationController: _transform,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(600),
              minScale: 0.35,
              maxScale: 2.5,
              onInteractionStart: (_) => _motion.stop(),
              child: RepaintBoundary(
                child: SizedBox(
                  width: widget.canvasSize.width,
                  height: widget.canvasSize.height,
                  child: widget.child,
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: GlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                radius: 24,
                borderWidth: 0,
                depth: 0.35,
                interactive: false,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Alejar',
                      icon: const Icon(Icons.remove_rounded),
                      onPressed: () => _zoom(0.8),
                    ),
                    IconButton(
                      tooltip: 'Centrar Nano',
                      icon: const Icon(Icons.my_location_rounded),
                      onPressed: () => _move(_home(size)),
                    ),
                    IconButton(
                      tooltip: 'Acercar',
                      icon: const Icon(Icons.add_rounded),
                      onPressed: () => _zoom(1.25),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
