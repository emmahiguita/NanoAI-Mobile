import 'package:flutter/material.dart';
import '../../../core/widgets/navigation/nano_input_tool_logo.dart';
import 'nano_assistant_tools.dart';

/// Selector desplegable inline de las cinco funciones de Búho AI.
///
/// - QUÉ HACE: Permite cambiar entre Conversar, Leer pantalla, Controlar apps,
///   WhatsApp y Descargar enlace dentro del propio panel sin abrir diálogos modales.
/// - CÓMO FUNCIONA: Expande una lista compacta monocroma bajo la cabecera con
///   [AnimatedSize] y aplica [onSelected] de forma síncrona al tocar cualquier opción.
/// - POR QUÉ: Evita que `showGeneralDialog` dispare `NanoGlassWindowTracker` y
///   oculte Búho AI con `Offstage`, garantizando selección instantánea y 100% fiable.
class NanoAssistantToolSelector extends StatefulWidget {
  const NanoAssistantToolSelector({
    super.key,
    required this.activeTool,
    required this.onSelected,
    this.enabled = true,
    this.onOptions,
  });

  final String activeTool;
  final ValueChanged<String> onSelected;
  final bool enabled;
  final ValueChanged<BuildContext>? onOptions;

  @override
  State<NanoAssistantToolSelector> createState() => _ToolSelectorState();
}

class _ToolSelectorState extends State<NanoAssistantToolSelector> {
  bool _expanded = false;

  void _toggle() {
    if (!widget.enabled) return;
    setState(() => _expanded = !_expanded);
  }

  void _pick(String key) {
    setState(() => _expanded = false);
    if (widget.enabled) widget.onSelected(key);
  }

  /// Construye la píldora cabecera y, cuando está abierta, la lista compacta inline.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final current = NanoAssistantTool.fromKey(widget.activeTool);
    final open = _expanded && widget.enabled;

    return Builder(
      builder: (anchor) => Material(
        color: colors.surface.withValues(alpha: .34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: widget.enabled ? _toggle : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      if (current.key == 'WhatsApp' && widget.onOptions != null)
                        IconButton(
                          tooltip: 'Funciones de WhatsApp',
                          visualDensity: VisualDensity.compact,
                          onPressed: widget.enabled
                              ? () => widget.onOptions!(anchor)
                              : null,
                          icon: _ToolIcon(tool: current),
                        )
                      else
                        _ToolIcon(tool: current),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          current.label,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      Icon(
                        open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 20,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (open) ...[
                Divider(
                  height: 1,
                  thickness: 0.6,
                  color: colors.onSurface.withValues(alpha: 0.08),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final tool in NanoAssistantTool.all)
                        _ToolOptionRow(
                          tool: tool,
                          selected: tool.key == widget.activeTool,
                          onTap: () => _pick(tool.key),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila compacta monocroma para cada herramienta dentro del menú desplegable inline.
class _ToolOptionRow extends StatelessWidget {
  const _ToolOptionRow({
    required this.tool,
    required this.selected,
    required this.onTap,
  });
  final NanoAssistantTool tool;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.onSurface.withValues(alpha: 0.09) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              _ToolIcon(tool: tool, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tool.label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: selected ? colors.onSurface : colors.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
              if (selected) Icon(Icons.check_rounded, size: 16, color: colors.onSurface),
            ],
          ),
        ),
      ),
    );
  }
}

/// WhatsApp conserva su icono Nano; las otras funciones usan símbolos monocromos limpios.
class _ToolIcon extends StatelessWidget {
  const _ToolIcon({required this.tool, this.size = 20});
  final NanoAssistantTool tool;
  final double size;

  @override
  Widget build(BuildContext context) => tool.key == 'WhatsApp'
      ? NanoInputToolLogo(
          asset: 'assets/automation/whatsapp_personal_icon.webp',
          size: size + 2,
        )
      : Icon(
          tool.icon,
          size: size,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
}
