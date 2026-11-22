import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import '../../automation_visual_theme.dart';

/// Puente ligero entre los controles HUD del visor y la cámara 3D vectorial.
class McpGraphCameraBridge {
  final ValueNotifier<double> zoom = ValueNotifier<double>(1.0);
  VoidCallback? zoomIn;
  VoidCallback? zoomOut;
  VoidCallback? center;

  void dispose() => zoom.dispose();
}

/// Visor a pantalla completa de la constelación 3D con controles HUD superiores.
class McpGraphViewport extends StatefulWidget {
  const McpGraphViewport({
    super.key,
    required this.visual,
    required this.builder,
    this.extraControls = const [],
  });

  final AutomationVisualPalette visual;
  final Widget Function(
    BuildContext context,
    Size viewportSize,
    McpGraphCameraBridge camera,
  ) builder;
  final List<Widget> extraControls;

  @override
  State<McpGraphViewport> createState() => _McpGraphViewportState();
}

class _McpGraphViewportState extends State<McpGraphViewport> {
  final McpGraphCameraBridge _camera = McpGraphCameraBridge();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// Despliega el lienzo 3D full-bleed y cápsulas superiores sin tapar el dock.
  @override
  Widget build(BuildContext context) {
    final visual = widget.visual;
    return LayoutBuilder(
      builder: (context, bounds) {
        final size = bounds.biggest;
        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(child: widget.builder(context, size, _camera)),
              if (widget.extraControls.isNotEmpty)
                Positioned(
                  left: 12,
                  top: 8,
                  child: GlassSurface(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    radius: 22,
                    borderWidth: 0,
                    depth: 0.35,
                    interactive: false,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.extraControls,
                    ),
                  ),
                ),
              Positioned(
                right: 12,
                top: 8,
                child: GlassSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  radius: 22,
                  borderWidth: 0,
                  depth: 0.35,
                  interactive: false,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Alejar',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        color: visual.text,
                        icon: const Icon(Icons.remove_rounded, size: 19),
                        onPressed: () => _camera.zoomOut?.call(),
                      ),
                      ValueListenableBuilder<double>(
                        valueListenable: _camera.zoom,
                        builder: (context, z, _) => Tooltip(
                          message: 'Centrar y ajustar',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _camera.center?.call(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              child: Text(
                                '${(z * 100).round()}%',
                                style: TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: visual.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Acercar',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        color: visual.text,
                        icon: const Icon(Icons.add_rounded, size: 19),
                        onPressed: () => _camera.zoomIn?.call(),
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
}
