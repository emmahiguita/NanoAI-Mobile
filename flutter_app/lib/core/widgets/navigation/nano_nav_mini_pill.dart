// QUÉ: estado reducido visible e identificable de la navegación.
// CÓMO: muestra destino, nombre y apertura en una píldora de altura mínima 36 px.
// POR QUÉ: tres puntos aislados no explicaban cómo recuperar los destinos.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../glass_surface.dart';
import 'nano_destination.dart';
import 'nano_input_tool_context.dart';
import 'nano_input_tool_logo.dart';
import 'nano_destination_icon.dart';
import 'nano_glyph.dart';

class NanoNavMiniPill extends StatelessWidget {
  static const double _touchPadding = 6;
  static const double _labelPadding = 5;
  static const double _surfaceMinHeight = 36;
  static const double minHeight = _surfaceMinHeight + 2 * _touchPadding;

  /// La etiqueta ampliada puede ocupar más que la altura mínima de la píldora.
  static double heightForLabel(double labelHeight) =>
      (labelHeight + 2 * (_touchPadding + _labelPadding)).clamp(
        minHeight,
        double.infinity,
      );

  const NanoNavMiniPill({
    super.key,
    required this.onExpand,
    this.destination = NanoDestination.automation,
    this.semanticLabel = 'Mostrar navegación',
    this.toolContext,
  });
  final VoidCallback onExpand;
  final NanoDestination destination;
  final String semanticLabel;
  final NanoInputToolContext? toolContext;

  /// Restaura navegación o tarea desde una píldora de cristal sin marco.
  /// Conserva el nombre accesible y el callback del propietario del dock.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tool = toolContext;
    final label = tool == null
        ? (destination == NanoDestination.automation
              ? 'Inicio'
              : destination.label)
        : '${tool.name} · ${tool.status}';
    return Semantics(
      button: true,
      label: tool == null
          ? '$semanticLabel. Sección actual: $label'
          : 'Mostrar tarea. ${tool.description}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onExpand();
        },
        child: Padding(
          // QUÉ: Franja táctil con píldora translúcida reducida.
          // CÓMO: Usa GlassSurface con intensity baja (0.05) y sin borde.
          // POR QUÉ: Elimina el halo blanco grueso al colapsar la barra de navegación.
          padding: const EdgeInsets.symmetric(vertical: _touchPadding),
          child: GlassSurface(
            interactive: false,
            radius: 999,
            opacity: .88,
            intensity: .05,
            borderWidth: 0,
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _surfaceMinHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: _labelPadding,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (tool == null)
                      NanoDestinationIcon(destination: destination, size: 20)
                    else
                      NanoInputToolLogo(asset: tool.asset, size: 20),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    NanoGlyph(
                      type: NanoGlyphType.chevronUp,
                      size: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
