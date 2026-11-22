// whatsapp_web_feed_switch.dart
//
// QUÉ HACE:
// Chip Material 3 compacto para controlar la conexión e inclusión de WhatsApp Web.
//
// PARA QUÉ SIRVE:
// Sustituye la tarjeta alta anterior por un chip M3 interactivo que ahorra espacio
// vertical en el panel de mensajería, permitiendo ver más chats de inmediato.
//
// CÓMO FUNCIONA:
// - Muestra icono de estado (verde si conectado, ámbar si espera QR, neutro si inactivo).
// - Al pulsar el cuerpo del chip conmuta la inclusión del feed en el hub (Riverpod).
// - El icono de acción lateral (open_in_new) abre directamente la pantalla de vinculación QR.
// - Un tooltip muestra el estado descriptivo en tiempo real al mantener presionado.
//
// DEPENDENCIAS:
// - whatsappWebFeedEnabledProvider, whatsappWebSessionProvider, whatsappWebConversationsProvider.
// - WhatsAppWebScreen para la navegación a la vista web.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/whatsapp_media_payload.dart';
import '../whatsapp_web/whatsapp_web_screen.dart';
import 'messaging_center_providers.dart';

/// Chip interactivo Material 3 para alternar el feed y abrir WhatsApp Web.
class WhatsAppWebFeedSwitch extends ConsumerWidget {
  const WhatsAppWebFeedSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabledAsync = ref.watch(whatsappWebFeedEnabledProvider);
    final session = ref.watch(whatsappWebSessionProvider).valueOrNull;
    final conversations = ref.watch(whatsappWebConversationsProvider).valueOrNull;
    final enabled = enabledAsync.valueOrNull ?? false;
    final connected = session?.status == WhatsAppWebSessionStatus.connected;
    final isSyncing = session?.status == WhatsAppWebSessionStatus.syncing;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    // Resumen semántico dinámico para el tooltip de accesibilidad
    final statusText = switch ((enabled, session?.status)) {
      (false, _) => 'Desactivado · Toca para activar chats Web en el panel',
      (true, WhatsAppWebSessionStatus.connected) =>
        'Conectado · ${conversations?.length ?? 0} chats observados',
      (true, WhatsAppWebSessionStatus.waitingForQr) =>
        'Esperando vinculación QR · Toca el icono para abrir',
      (true, WhatsAppWebSessionStatus.syncing) => 'Sincronizando WhatsApp Web…',
      _ => 'Restaurando sesión vinculada…',
    };

    // Color semántico sobrio según estado de sesión (sin bordes ni tonos neón).
    final statusColor = connected
        ? colors.primary
        : (isSyncing
            ? colors.secondary
            : (enabled ? colors.tertiary : colors.onSurfaceVariant));

    final chatCount = conversations?.length ?? 0;
    final labelText = connected && chatCount > 0
        ? 'WhatsApp Web ($chatCount)'
        : 'WhatsApp Web';

    return Tooltip(
      message: statusText,
      waitDuration: const Duration(milliseconds: 400),
      child: InputChip(
        avatar: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.public_rounded,
            size: 12,
            color: statusColor,
          ),
        ),
        label: Text(
          labelText,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: enabled
                ? (isDark ? Colors.white : const Color(0xFF0F172A))
                : (isDark ? Colors.white70 : const Color(0xFF475569)),
          ),
        ),
        selected: enabled,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(
          color: connected && enabled
              ? colors.primary.withValues(alpha: 0.35)
              : colors.outlineVariant.withValues(alpha: isDark ? 0.45 : 0.70),
          width: 0.8,
        ),
        backgroundColor: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.white.withValues(alpha: 0.6),
        selectedColor: colors.primary.withValues(alpha: 0.14),
        deleteIcon: Icon(
          Icons.open_in_new_rounded,
          size: 13,
          color: isDark ? Colors.white70 : colors.onSurfaceVariant,
        ),
        deleteButtonTooltipMessage: connected ? 'Abrir WhatsApp Web' : 'Vincular WhatsApp Web',
        onDeleted: () => WhatsAppWebScreen.navigateTo(context),
        onSelected: enabledAsync.isLoading
            ? null
            : (value) async {
                try {
                  await ref
                      .read(whatsappWebFeedEnabledProvider.notifier)
                      .setEnabled(value);
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo guardar la conexión de WhatsApp Web.',
                      ),
                    ),
                  );
                }
              },
      ),
    );
  }
}
