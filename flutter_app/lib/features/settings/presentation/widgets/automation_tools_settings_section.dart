import 'package:flutter/material.dart';
import '../../../../core/theme/nano_transitions.dart';
import '../../../automation/presentation/automation_visual_theme.dart';
import '../../../automation/presentation/widgets/settings_tile_components.dart';
import '../../../automation/presentation/screens/mcp_skills_hub_screen.dart';
import '../../../automation/presentation/screens/automation_dev_screen.dart';
import '../../../automation/presentation/bot_studio/bot_studio_screen.dart';

/// Accesos canonicos a herramientas y diagnostico; no reconstruye sus pantallas.
class AutomationToolsSettingsSection extends StatelessWidget {
  const AutomationToolsSettingsSection({super.key});

  /// Mantiene la navegacion y el retorno existentes desde el unico centro de Ajustes.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AutomationSectionLabel('Herramientas y diagnóstico'),
      SettingsCard(
        children: [
          SettingsRow(
            icon: Icons.hub_outlined,
            title: 'Conexiones y herramientas',
            subtitle: 'MCP, skills y capacidades disponibles',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const McpSkillsHubScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: Icons.smart_toy_outlined,
            title: 'Agentes personalizados',
            subtitle: 'Administrar bots especializados',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(builder: (_) => const BotStudioScreen()),
            ),
          ),
          SettingsRow(
            icon: Icons.terminal_rounded,
            title: 'Consola de desarrollo',
            subtitle: 'Inspección de interfaz y diagnóstico',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const AutomationDevScreen(),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
