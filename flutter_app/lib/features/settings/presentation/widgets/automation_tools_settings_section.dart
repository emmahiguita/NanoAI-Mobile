import 'package:flutter/cupertino.dart';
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
            icon: CupertinoIcons.wrench,
            title: 'Modo Desarrollador y Consola',
            subtitle: 'Activar opciones de desarrollador, permisos y diagnóstico',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const AutomationDevScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.bolt_horizontal_circle,
            title: 'Flasheador y Sistema',
            subtitle: 'Sideload APK, particiones A/B, bootloader y Shizuku-ADB',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const NanoFlasherToolsScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.doc_text_search,
            title: 'Estudio Documental',
            subtitle: 'Escáner PDF/Office, RAG, lógica y calculadora',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const DocumentStudioScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.square_stack_3d_up,
            title: 'Gestor de Skills',
            subtitle: 'Importar SKILL.md, plantillas y automatizaciones',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const SkillManagerScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.cube_box,
            title: 'Conexiones y herramientas',
            subtitle: 'MCP, skills y capacidades disponibles',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const McpSkillsHubScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.sparkles,
            title: 'Agentes personalizados',
            subtitle: 'Administrar bots especializados',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(builder: (_) => const BotStudioScreen()),
            ),
          ),
        ],
      ),
    ],
  );
}
