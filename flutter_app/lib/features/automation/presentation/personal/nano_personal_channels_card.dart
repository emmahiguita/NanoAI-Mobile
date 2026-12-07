// nano_personal_channels_card.dart
//
// QUÉ HACE:
// Renderiza la tarjeta de canales de mensajería (WhatsApp Personal, Telegram Android,
// Telegram Bot API oficial y Gmail) dentro de la pestaña de Canales de Nano Personal.
//
// CÓMO FUNCIONA:
// Conecta los interruptores de WhatsApp y Telegram a [ruleRegistryProvider], y enlaza
// Telegram Bot API con [telegramBotRuntimeProvider] y [TelegramBotConfigDialog].
//
// POR QUÉ:
// Mantiene `nano_personal_channels_tab.dart` por debajo de 199 líneas con SRP claro.

library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../application/bot/telegram_bot_providers.dart';
import '../../engine/messaging/messaging_package.dart';
import '../bot_studio/telegram_bot_config_dialog.dart';
import '../widgets/settings_tile_components.dart';

/// Tarjeta reactiva de canales configurables en Android para Nano Personal y Bots.
class NanoPersonalChannelsCard extends ConsumerWidget {
  const NanoPersonalChannelsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ruleRegistry = ref.watch(ruleRegistryProvider);
    final isWppActive = ruleRegistry.isWhatsAppRuleActive(
      MessagingPackage.whatsapp,
    );
    final isTelegramActive = ruleRegistry.isChannelRuleActive(
      MessagingPackage.telegramOrg,
    );
    final tgBot = ref.watch(telegramBotRuntimeProvider);

    return SettingsCard(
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
              final reg = ref.read(ruleRegistryProvider);
              v
                  ? reg.seedWhatsAppRule(MessagingPackage.whatsapp)
                  : reg.removeWhatsAppRule(MessagingPackage.whatsapp);
            },
          ),
          showChevron: false,
        ),
        SettingsRow(
          icon: CupertinoIcons.paperplane,
          title: 'Telegram (Notificaciones Android)',
          subtitle: isTelegramActive
              ? 'Regla habilitada · Lectura y respuestas desde notificaciones'
              : 'Inactivo · Toca para activar atención en Telegram',
          trailing: Switch.adaptive(
            value: isTelegramActive,
            onChanged: (v) {
              final reg = ref.read(ruleRegistryProvider);
              v
                  ? reg.seedChannelRule(MessagingPackage.telegramOrg)
                  : reg.removeChannelRule(MessagingPackage.telegramOrg);
            },
          ),
          showChevron: false,
        ),
        SettingsRow(
          icon: Icons.smart_toy_outlined,
          title: 'Telegram Bot API (BotFather)',
          subtitle: tgBot.configured
              ? '${tgBot.botUsername} · ${tgBot.running ? "Escuchando" : "Pausado"} · ${tgBot.processedCount} resp.'
              : 'Conecta un bot oficial con token de @BotFather',
          trailing: ValueBadge(
            label: tgBot.running
                ? 'Activo'
                : (tgBot.configured ? 'Pausado' : 'Configurar'),
          ),
          onTap: () => TelegramBotConfigDialog.show(context),
        ),
        const SettingsRow(
          icon: CupertinoIcons.mail,
          title: 'Gmail / Correo',
          subtitle: 'Sin conexión configurada desde esta pantalla',
          trailing: ValueBadge(label: 'Sin conexión'),
        ),
      ],
    );
  }
}
