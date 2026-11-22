/// Banner de iOS para vincular o activar WhatsApp Web como canal de lectura y respuesta.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/whatsapp_media_payload.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'messaging_center_banners.dart';
import 'messaging_center_providers.dart';

/// Muestra el estado del puente WhatsApp Web en iOS cuando aún no está vinculado.
class MessagingIosWebBanner extends ConsumerWidget {
  const MessagingIosWebBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Platform.isIOS) return const SizedBox.shrink();
    final enabled = ref.watch(whatsappWebFeedEnabledProvider).valueOrNull;
    if (enabled == null) return const SizedBox.shrink();
    final session = ref.watch(whatsappWebSessionProvider).valueOrNull;
    if (enabled && session?.status == WhatsAppWebSessionStatus.connected) {
      return const SizedBox.shrink();
    }

    final waitingQr =
        enabled && session?.status == WhatsAppWebSessionStatus.waitingForQr;
    final title = !enabled
        ? 'WhatsApp Web desactivado en iOS'
        : waitingQr
        ? 'Vincula WhatsApp Web'
        : 'Conectando WhatsApp Web…';
    final subtitle = !enabled
        ? 'En iOS, Nano lee y responde tus chats desde WhatsApp Web integrado.'
        : waitingQr
        ? 'Escanea el código QR o vincula por teléfono para responder dentro de Nano.'
        : 'Restaurando la sesión vinculada para leer y responder mensajes.';

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: MessagingPermissionBanner(
        icon: !enabled
            ? Icons.public_off_rounded
            : Icons.qr_code_scanner_rounded,
        color: waitingQr ? scheme.primary : scheme.secondary,
        title: title,
        subtitle: subtitle,
        actionLabel: !enabled ? 'Activar' : 'Abrir Web',
        onAction: () async {
          if (!enabled) {
            await ref
                .read(whatsappWebFeedEnabledProvider.notifier)
                .setEnabled(true);
          }
          if (context.mounted) {
            await WhatsAppWebScreen.navigateTo(context);
          }
        },
      ),
    );
  }
}
