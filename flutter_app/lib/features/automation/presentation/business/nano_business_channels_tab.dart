// nano_business_channels_tab.dart
//
// QUÉ HACE:
// Conecta la pestaña Canales de Nano Negocio con el centro único de canales del
// dispositivo ([showMessagingChannelSheet]), la bandeja de Mensajería y Meta Cloud.
//
// CÓMO FUNCIONA:
// Muestra el estado real de los canales activos (WhatsApp Business, Meta/Instagram,
// Facebook Messenger, Telegram, etc.) y delega la activación a la hoja única de canales
// en lugar de duplicar switches locales.
//
// POR QUÉ EXISTE:
// Mantiene una única fuente de verdad para canales y conserva el acceso a Meta Cloud (< 115 líneas).
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/messaging/messaging_package.dart';
import '../messaging_center/messaging_center_providers.dart';
import '../messaging_center/messaging_channel_sheet.dart';
import '../widgets/settings_row.dart';
import 'meta_business_lines_screen.dart';
import 'nano_business_sections.dart';

/// Vista comercial de canales sin duplicar interruptores locales por app.
class NanoBusinessChannelsTab extends ConsumerWidget {
  const NanoBusinessChannelsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(ruleRegistryProvider);
    final w4bActive = registry.isWhatsAppRuleActive(
      MessagingPackage.whatsappBusiness,
    );
    final activeChannels = MessagingPackage.known
        .where(registry.isChannelRuleActive)
        .length;
    final access = Platform.isAndroid
        ? ref.watch(notificationAccessProvider)
        : null;
    final connection = access?.valueOrNull;
    final status = switch (connection) {
      _ when !Platform.isAndroid => 'Solo disponible en Android',
      _ when access?.isLoading == true => 'Comprobando…',
      null => 'Sin verificar',
      _ when !connection.accessGranted => 'Permiso pendiente',
      _ when !connection.connected => 'Listener pausado',
      _ => 'Conectado',
    };

    return NanoBusinessList(
      children: [
        NanoBusinessSection(
          'Canales del dispositivo',
          children: [
            SettingsRow(
              icon: CupertinoIcons.chat_bubble_2,
              title: 'Canales y permisos',
              subtitle:
                  '${w4bActive ? "WA Business activo" : "WA Business pausado"} · '
                  '$activeChannels activos · $status',
              onTap: () => showMessagingChannelSheet(context, ref),
            ),
            SettingsRow(
              icon: CupertinoIcons.tray_full,
              title: 'Asignar chats',
              subtitle: 'Elige qué conversaciones atiende este negocio.',
              onTap: () => context.push('/automation/messages'),
            ),
          ],
        ),
        NanoBusinessSection(
          'Meta Cloud API',
          children: [
            SettingsRow(
              icon: CupertinoIcons.cloud,
              title: 'Líneas y plantillas oficiales',
              subtitle: 'Conexión API de Meta, bandeja y plantillas.',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MetaBusinessLinesScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
