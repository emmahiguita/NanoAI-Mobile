// nano_personal_channels_card.dart
//
// QUÉ HACE:
// Conecta la pestaña de Supervisión de Nano Personal con el centro único de canales
// ([showMessagingChannelSheet]) y con la integración oficial de Telegram Bot API.
//
// CÓMO FUNCIONA:
// Cuenta los canales reales activos en [ruleRegistryProvider] y abre la hoja canónica
// de canales (WhatsApp, Telegram, Meta/Messenger/Instagram, SMS, etc.) sin duplicar
// switches ni mostrar filas placeholder.
//
// POR QUÉ:
// Conserva una sola fuente de verdad para canales y cumple SRP (< 75 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../application/bot/telegram_bot_providers.dart';
import '../../engine/messaging/messaging_package.dart';
import '../bot_studio/telegram_bot_config_dialog.dart';
import '../messaging_center/messaging_channel_sheet.dart';
import '../widgets/settings_tile_components.dart';

/// Accesos canónicos de canales y bot oficial desde Nano Personal.
class NanoPersonalChannelsCard extends ConsumerWidget {
  const NanoPersonalChannelsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ruleRegistry = ref.watch(ruleRegistryProvider);
    final activeChannels = MessagingPackage.known
        .where(ruleRegistry.isChannelRuleActive)
        .length;
    final tgBot = ref.watch(telegramBotRuntimeProvider);

    return SettingsCard(
      children: [
        SettingsRow(
          icon: CupertinoIcons.chat_bubble_2,
          title: 'Canales de mensajería',
          subtitle: activeChannels > 0
              ? '$activeChannels canal(es) activos · WhatsApp, Telegram, Meta y más'
              : 'Activa WhatsApp, Telegram, Messenger, Instagram y más',
          trailing: ValueBadge(
            label: activeChannels > 0 ? '$activeChannels activos' : 'Configurar',
          ),
          onTap: () => showMessagingChannelSheet(context, ref),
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
      ],
    );
  }
}
