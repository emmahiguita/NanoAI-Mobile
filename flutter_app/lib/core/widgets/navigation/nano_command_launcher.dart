// nano_command_launcher.dart — Barra de escritura y reconocimiento de accesos compacta.
// QUÉ HACE: Presenta el acceso rápido a órdenes contextuales, botón de adjuntos (+),
// reconocimiento de accesos (WhatsApp, Linux, etc.) y buscador integrado.
// CÓMO FUNCIONA: Despliega una fila horizontal sin contenedor externo redundante,
// integrándose armónicamente dentro del NanoNavBarContainer unificado.
// POR QUÉ: Elimina la colisión de cápsulas dobles y bordes duplicados (< 100 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nano_input_tool_controls.dart';
import 'nano_input_tool_context.dart';

class NanoCommandLauncher extends StatelessWidget {
  const NanoCommandLauncher({
    super.key,
    required this.controls,
    required this.onWrite,
    required this.onNavigate,
    required this.maxWidth,
    this.tool,
    this.brightness,
  });

  final NanoInputToolControls controls;
  final NanoInputToolContext? tool;
  final VoidCallback onWrite, onNavigate;
  final double maxWidth;
  final Brightness? brightness;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = (brightness ?? theme.brightness) == Brightness.dark;

    return SizedBox(
      height: 38,
      child: Row(
        children: [
          // 1. Botón (+) de adjuntos y complementos con color primario del tema
          Builder(
            builder: (anchor) => IconButton(
              tooltip: 'Adjuntos y complementos',
              onPressed: () => (controls.onAdd ?? controls.onOptions)(anchor),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                CupertinoIcons.plus,
                size: 18,
                color: scheme.primary,
              ),
            ),
          ),

          // 2. Reconocimiento de acceso/ejecutor activo
          if (controls.selected) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: NanoInputToolButton(controls: controls),
            ),
          ],

          // 3. Campo de orden/escritura adaptado al tema universal
          Expanded(
            child: InkWell(
              onTap: onWrite,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tool?.status ?? 'Escribir una orden…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant.withValues(
                        alpha: isDark ? 0.85 : 0.75,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 4. Acceso rápido a búsqueda / dictado con color del tema
          IconButton(
            tooltip: 'Escribir o buscar',
            onPressed: onWrite,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(
              CupertinoIcons.search,
              size: 17,
              color: scheme.primary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
