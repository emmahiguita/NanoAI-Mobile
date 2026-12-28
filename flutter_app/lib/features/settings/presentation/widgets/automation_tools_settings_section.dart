// automation_tools_settings_section.dart — Diagnóstico y Consola de desarrollo en Ajustes.
//
// QUÉ HACE:
// Expone exclusivamente la Consola de desarrollo y el diagnóstico de segundo plano dentro
// del bloque "Avanzado y diagnóstico" de Ajustes.
//
// CÓMO FUNCIONA:
// Enlaza con [AutomationDevScreen] y [BackgroundAutomationCard(diagnosticsOnly: true)]
// sin repetir herramientas de creación que ahora viven únicamente en el Menú Lateral.
//
// POR QUÉ EXISTE:
// Mantiene Ajustes enfocado 100% en configuración y diagnóstico técnico (< 50 líneas, SRP).
library;

import 'package:flutter/cupertino.dart';
import '../../../../core/theme/nano_transitions.dart';
import '../../../automation/presentation/automation_visual_theme.dart';
import '../../../automation/presentation/screens/automation_dev_screen.dart';
import '../../../automation/presentation/widgets/settings_tile_components.dart';
import '../../../automation/presentation/widgets/whatsapp_integration_cards.dart';

/// Sección técnica pura de diagnóstico y Consola de desarrollo dentro de Ajustes.
class AutomationToolsSettingsSection extends StatelessWidget {
  const AutomationToolsSettingsSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AutomationSectionLabel('Desarrollo'),
      SettingsCard(
        children: [
          SettingsRow(
            icon: CupertinoIcons.chevron_left_slash_chevron_right,
            title: 'Consola de desarrollo',
            subtitle: 'Inspección de interfaz, benchmarks y diagnóstico',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const AutomationDevScreen(),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const AutomationSectionLabel('Diagnóstico de segundo plano'),
      const BackgroundAutomationCard(diagnosticsOnly: true),
    ],
  );
}
