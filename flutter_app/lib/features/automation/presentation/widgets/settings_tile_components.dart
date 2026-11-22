import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';

export 'settings_row.dart' show SettingsRow;

/// Categorías temáticas de la configuración de automatización.
enum AutomationSettingsCategory {
  general('General', Icons.bolt_rounded),
  whatsapp('WhatsApp', Icons.chat_bubble_outline_rounded),
  brain('Memoria', Icons.psychology_outlined),
  system('Sistema', Icons.tune_rounded);

  final String label;
  final IconData icon;
  const AutomationSettingsCategory(this.label, this.icon);
}

/// Contenedor plano de configuración con divisores internos sin tarjetas.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  /// Agrupa filas compartidas con un separador discreto alineado con el texto.
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var index = 0; index < children.length; index++) ...[
        children[index],
        if (index != children.length - 1)
          const Divider(height: 1, thickness: 0.6, indent: 48, endIndent: 8),
      ],
    ],
  );
}

/// Etiqueta de valor M3 de una sola línea para indicar estados en las filas.
class ValueBadge extends StatelessWidget {
  const ValueBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        color: visual.accent,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Indicador semántico de estado activo de solo lectura.
class ReadonlyStatus extends StatelessWidget {
  const ReadonlyStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final success = AutomationVisual.of(context).success;
    return Semantics(
      label: 'Activo',
      // Semantics ya provee el label; Tooltip es redundante y dispara Overlay.of()
      child: Icon(Icons.check_circle_rounded, color: success, size: 18),
    );
  }
}
