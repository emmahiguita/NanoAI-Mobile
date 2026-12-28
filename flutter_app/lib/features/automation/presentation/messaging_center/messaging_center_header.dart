// messaging_center_header.dart
//
// QUÉ HACE:
// Dibuja la cabecera principal del Centro de Mensajería con título, contador de
// mensajes pendientes, botón directo de Nuevo mensaje/Difusión y menú de opciones.
//
// CÓMO FUNCIONA:
// Observa `pendingRepliesCountProvider`, expone el compositor de difusión en 1 toque
// (`WhatsAppMessageComposer.show`) y delega perfiles/canales a [MessagingOptionsMenu].
//
// POR QUÉ EXISTE:
// Mantiene las acciones frecuentes visibles en 1 toque sin saturar ni duplicar controles (< 95L).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../../core/widgets/navigation/nano_library_navigation.dart';
import '../business/business_library_section_tabs.dart';
import '../multimedia_composer/whatsapp_message_composer.dart';
import 'messaging_center_providers.dart';
import 'messaging_channel_sheet.dart';
import 'messaging_glass_icon_button.dart';
import 'messaging_options_menu.dart';

class MessagingCenterHeader extends ConsumerWidget {
  const MessagingCenterHeader({super.key, this.onConnectApp});
  final VoidCallback? onConnectApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final unread = ref.watch(pendingRepliesCountProvider);
    return Hero(
      tag: 'nano_messaging_hero',
      child: Material(
        type: MaterialType.transparency,
        child: NanoDrawerHeader(
          child: Row(
            children: [
              if (Navigator.of(context).canPop())
                IosGlassIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Volver',
                  size: 28,
                  iconSize: 15,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Mensajería',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    Text(
                      unread > 0
                          ? '$unread sin leer'
                          : 'Sin mensajes pendientes',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IosGlassIconButton(
                icon: Icons.storefront_outlined,
                tooltip: 'Abrir Nano Tienda',
                size: 32,
                iconSize: 17,
                onTap: () {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    NanoLibraryNavigation.open(
                      router: router,
                      section: BusinessLibrarySection.store,
                    );
                  }
                },
              ),
              const SizedBox(width: 4),
              IosGlassIconButton(
                icon: CupertinoIcons.square_pencil,
                tooltip: 'Nuevo mensaje o difusión',
                size: 32,
                iconSize: 17,
                onTap: () => WhatsAppMessageComposer.show(context),
              ),
              const SizedBox(width: 4),
              MessagingOptionsMenu(
                onOpenChannels:
                    onConnectApp ??
                    () => showMessagingChannelSheet(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
