import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';
import '../../domain/messaging_platform.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'notification_history_provider.dart'
    show notificationHistoryConversationsProvider;
import 'messaging_center_providers.dart';

/// [MessagingEmptyState]
///
/// QUÉ HACE:
/// Despliega el estado vacío limpio y honesto cuando no hay mensajes recibidos
/// ni conversaciones activas registradas en los filtros seleccionados.
///
/// CÓMO FUNCIONA:
/// Muestra un icono estético de mensajería con brillo sutil y un botón de "Actualizar"
/// que resetea los filtros de búsqueda y categoría para refrescar el stream de Android.
///
/// POR QUÉ:
/// Desacopla la lógica de visualización del estado vacío para mantener los componentes
/// modulares (< 200 líneas) conforme al principio de responsabilidad única.
class MessagingEmptyState extends ConsumerWidget {
  const MessagingEmptyState({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived =
        ref.watch(selectedCategoryTabProvider) ==
        MessagingCategoryFilter.archived;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;

    void refresh() {
      HapticFeedback.selectionClick();
      // Recarga el archivo local y el snapshot activo; ambos alimentan la lista.
      ref.invalidate(notificationHistoryConversationsProvider);
      ref.invalidate(liveNotificationsProvider);
      ref.invalidate(allHubConversationsProvider);
      ref.invalidate(archivedConversationIdsProvider);
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.chat_bubble_2,
            size: 42,
            color: isDark
                ? Colors.white.withValues(alpha: 0.78)
                : colors.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          Text(
            archived
                ? 'Sin conversaciones archivadas'
                : 'Sin conversaciones registradas',
            style: TextStyle(
              color: isDark ? Colors.white : colors.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            archived
                ? 'Las conversaciones que archives en Nano aparecerán aquí.'
                : Platform.isIOS
                ? 'En iOS, Nano sincroniza y responde tus chats mediante WhatsApp Web integrado o Meta Cloud.'
                : 'Nano guardará los mensajes nuevos que Android muestre en notificaciones. No se importan chats antiguos de WhatsApp.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.54)
                  : colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (!archived && Platform.isIOS)
                FilledButton.tonalIcon(
                  onPressed: () => WhatsAppWebScreen.navigateTo(context),
                  icon: const Icon(Icons.public_rounded, size: 16),
                  label: const Text('Abrir WhatsApp Web'),
                ),
              NanoLiquidButtonSurface(
                colors: colors,
                isDark: isDark,
                radius: 22,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: refresh,
                    borderRadius: BorderRadius.circular(22),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Actualizar',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
