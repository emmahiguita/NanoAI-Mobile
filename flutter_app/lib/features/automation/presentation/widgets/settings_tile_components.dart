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

/// Contenedor de tarjeta de configuración con bordes y divisores internos.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  /// Agrupa filas compartidas con un separador discreto alineado con el texto.
  Widget build(BuildContext context) => AutomationSurfaceCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var index = 0; index < children.length; index++) ...[
          children[index],
          if (index != children.length - 1)
            const Divider(height: 1, thickness: 0.5, indent: 60, endIndent: 12),
        ],
      ],
    ),
  );
}

/// Etiqueta de valor para indicar estados o selecciones actuales en las filas.
class ValueBadge extends StatelessWidget {
  const ValueBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: visual.accent.withValues(alpha: visual.isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: visual.accent.withValues(alpha: visual.isDark ? 0.65 : 0.40),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: visual.isDark ? const Color(0xFFFFD6A4) : visual.accent,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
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
