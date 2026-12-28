// automation_agents_settings_section.dart
//
// QUÉ HACE:
// Centraliza en Ajustes el acceso a los perfiles de agente (Nano Personal y Nano Negocio),
// los canales de mensajería conectados, WhatsApp Web y las reglas de automatización.
//
// CÓMO FUNCIONA:
// Renderiza un bloque único [SettingsCard] conectado a las pantallas canónicas
// ([NanoPersonalScreen], [NanoBusinessScreen], [showMessagingChannelSheet],
// [WhatsAppWebScreen] y [AutomationRulesScreen]) sin duplicar estado local.
//
// POR QUÉ EXISTE:
// Evita dispersar la configuración de agentes y canales entre Inicio, Drawer y
// múltiples acordeones, manteniendo Ajustes como fuente única de verdad (< 115 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/nano_transitions.dart';
import '../../../automation/presentation/automation_visual_theme.dart';
import '../../../automation/presentation/messaging_center/messaging_channel_sheet.dart';
import '../../../automation/presentation/personal/nano_personal_screen.dart';
import '../../../automation/presentation/screens/automation_rules_screen.dart';
import '../../../automation/presentation/widgets/settings_tile_components.dart';

/// Sección canónica de perfiles de agente y canales dentro de Ajustes.
class AutomationAgentsSettingsSection extends ConsumerWidget {
  const AutomationAgentsSettingsSection({super.key});

  /// Expone cada perfil y canal en una fila directa con transición consistente.
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AutomationSectionLabel('Perfiles y canales'),
      SettingsCard(
        children: [
          SettingsRow(
            icon: CupertinoIcons.person_crop_circle,
            title: 'Nano Personal',
            subtitle: 'Identidad, estilo, tiempos, memorias y contactos',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const NanoPersonalScreen(),
              ),
            ),
          ),
          SettingsRow(
            icon: CupertinoIcons.chat_bubble_2,
            title: 'Canales y permisos de mensajería',
            subtitle: 'WhatsApp, Business, Telegram y acceso a notificaciones',
            onTap: () => showMessagingChannelSheet(context, ref),
          ),
          SettingsRow(
            icon: CupertinoIcons.slider_horizontal_3,
            title: 'Reglas de automatización',
            subtitle: 'Activar, pausar o crear reglas automáticas',
            onTap: () => Navigator.of(context).push(
              nanoGlassPageRoute<void>(
                builder: (_) => const AutomationRulesScreen(),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
    ],
  );
}
