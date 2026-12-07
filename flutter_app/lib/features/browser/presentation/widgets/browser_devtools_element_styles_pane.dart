// browser_devtools_element_styles_pane.dart — Subpanel de Box Model, CSS Computado y Edición DOM.
// QUÉ HACE: Muestra selector CSS, XPath, dimensiones reales (`W×H`), Box Model, editor `element.style`
//   interactivo en vivo y reglas `getComputedStyle` del nodo seleccionado.
// CÓMO FUNCIONA: Adapta su altura máxima al viewport (vertical u horizontal) mediante `maxHeight`
//   y aplica mutaciones reales sobre el DOM sin recargar la página.
// POR QUÉ EXISTE: Separa la edición de estilos del árbol DOM manteniendo SRP (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_service_snapshot.dart';
import 'browser_dialog_helper.dart';

/// Tarjeta acoplada inferior que inspecciona y edita estilos reales del nodo DOM activo.
class BrowserDevToolsElementStylesPane extends StatelessWidget {
  const BrowserDevToolsElementStylesPane({
    super.key,
    required this.element,
    required this.cssController,
    required this.maxHeight,
    required this.onApplyCss,
    required this.onClose,
  });

  final BrowserInspectedElement element;
  final TextEditingController cssController;
  final double maxHeight;
  final VoidCallback onApplyCss;
  final VoidCallback onClose;

  /// Copia un selector o ruta XPath al portapapeles de forma segura sin asumir Scaffold padre.
  void _copy(BuildContext context, String val, String label) {
    Clipboard.setData(ClipboardData(text: val));
    BrowserDialogHelper.showFeedback(context, '$label copiado al portapapeles');
  }

  /// Construye el inspector compacto con adaptación automática a modo horizontal móvil.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight.clamp(92.0, 168.0)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${element.selector} · ${element.width.round()}×${element.height.round()}px',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => _copy(context, element.selector, 'Selector CSS'),
                    child: const Text('CSS', style: TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => _copy(context, element.xpath, 'XPath'),
                    child: const Text('XPath', style: TextStyle(fontFamily: 'Inter', fontSize: 10.5)),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 15),
                  ),
                ],
              ),
              Text(
                'Box: margin(${element.margin}) · border(${element.border}) · padding(${element.padding})',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 10,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: cssController,
                      style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                      decoration: const InputDecoration(
                        hintText: 'element.style en vivo (ej. outline: 2px solid cyan)',
                        isDense: true,
                      ),
                      onSubmitted: (_) => onApplyCss(),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onApplyCss,
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                element.computedStyles.entries
                    .map((e) => '${e.key}: ${e.value};')
                    .join('  '),
                style: const TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 10.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
