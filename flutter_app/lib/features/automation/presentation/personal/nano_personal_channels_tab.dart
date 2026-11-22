/// NANO-PERSONAL-CHANNELS-TAB — Pestaña "Supervisión y Canales" de Nano Personal.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'nano_personal_tab_padding.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../domain/automation_policy.dart' show AgentAutomationMode;
import '../../engine/messaging/messaging_package.dart';
import '../../personal_agent/domain/conversation_autonomy_mode.dart';
import '../automation_visual_theme.dart';
import '../widgets/settings_tile_components.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'nano_personal_cloud_api_card.dart';

part 'nano_personal_ios_channels.part.dart';

class NanoPersonalChannelsTab extends ConsumerWidget {
  const NanoPersonalChannelsTab({super.key});

  /// En iOS ofrece el acceso Web existente, donde no hay lector de notificaciones de WhatsApp.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return const _IosPersonalChannels();
    }

    final theme = Theme.of(context);
    final visual = AutomationVisual.of(context);
    final ruleRegistry = ref.watch(ruleRegistryProvider);
    final isWppActive = ruleRegistry.isWhatsAppRuleActive(
      MessagingPackage.whatsapp,
    );

    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final autonomyMode = ConversationAutonomyModeName.fromName(
      settings.waAutonomyMode,
    );

    return ListView(
      padding: nanoPersonalTabPadding(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const NanoPersonalCloudApiCard(),
        const AutomationSectionLabel('Modo de Supervisión y Envío'),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Define cuánto control tiene Nano para responder por sí mismo.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: visual.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<ConversationAutonomyMode>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: WidgetStateProperty.all(
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: ConversationAutonomyMode.suggestions,
                    label: Text(
                      'Borrador',
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ButtonSegment(
                    value: ConversationAutonomyMode.safeAuto,
                    label: Text(
                      'Seguro',
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ButtonSegment(
                    value: ConversationAutonomyMode.autonomous,
                    label: Text(
                      'Autónomo',
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                emptySelectionAllowed:
                    autonomyMode == ConversationAutonomyMode.disabled,
                selected: {
                  if (autonomyMode != ConversationAutonomyMode.disabled)
                    autonomyMode,
                },
                onSelectionChanged: (set) {
                  if (set.isEmpty) return;
                  final mode = set.first;
                  settingsNotifier.setWaAutonomyMode(mode.name);
                  settingsNotifier.setAgentAutomationMode(
                    mode == ConversationAutonomyMode.autonomous
                        ? AgentAutomationMode.autonomous
                        : AgentAutomationMode.assisted,
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                autonomyMode.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: visual.accent,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 12),
        const AutomationSectionLabel('Canales de Mensajería'),
        SettingsCard(
          children: [
            SettingsRow(
              icon: CupertinoIcons.chat_bubble_2,
              title: 'WhatsApp Personal',
              subtitle: isWppActive
                  ? 'Regla habilitada · Requiere acceso a notificaciones y un motor listo'
                  : 'Inactivo · Toca para activar atención',
              trailing: Switch.adaptive(
                value: isWppActive,
                onChanged: (v) {
                  if (v) {
                    ref
                        .read(ruleRegistryProvider)
                        .seedWhatsAppRule(MessagingPackage.whatsapp);
                  } else {
                    ref
                        .read(ruleRegistryProvider)
                        .removeWhatsAppRule(MessagingPackage.whatsapp);
                  }
                },
              ),
              showChevron: false,
            ),
            const SettingsRow(
              icon: CupertinoIcons.paperplane,
              title: 'Telegram',
              subtitle: 'Sin conexión configurada desde esta pantalla',
              trailing: ValueBadge(label: 'Sin conexión'),
            ),
            const SettingsRow(
              icon: CupertinoIcons.mail,
              title: 'Gmail / Correo',
              subtitle: 'Sin conexión configurada desde esta pantalla',
              trailing: ValueBadge(label: 'Sin conexión'),
            ),
          ],
        ),
      ],
    );
  }
}
