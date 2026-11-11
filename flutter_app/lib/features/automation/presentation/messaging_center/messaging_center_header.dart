import 'package:flutter/material.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/presentation/widgets/remote_inference_dialog.dart';
import 'messaging_center_providers.dart';
import 'messaging_channel_sheet.dart';
import 'messaging_glass_icon_button.dart';
import 'messaging_options_menu.dart';

/// Cabecera de una línea principal; conserva navegación, conexión y permisos.
class MessagingCenterHeader extends ConsumerWidget {
  const MessagingCenterHeader({super.key, this.onConnectApp});
  final VoidCallback? onConnectApp;

  /// Integra el Drawer con Atrás y las opciones de Mensajería en una sola fila.
  /// La inferencia remota configurada no se presenta como conexión PC verificada.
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
              MessagingOptionsMenu(
                onOpenRemote: () => showRemoteInferenceSheet(context),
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
