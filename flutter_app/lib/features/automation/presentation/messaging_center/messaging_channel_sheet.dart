// messaging_channel_sheet.dart
// QUÉ HACE: Ventana flotante Liquid Glass para la gestión limpia de canales de mensajería y permisos.
// CÓMO FUNCIONA: Despliega showNanoGlassWindow con canales activos en estilo monocromático y estado de permisos.
// POR QUÉ: Diseño depurado, profesional, sin colores estridentes ni iconos saturados (< 100 líneas).
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/messaging/messaging_package.dart';
import '../../executors/notification_executor_provider.dart';
import 'messaging_center_providers.dart';

part 'messaging_channel_catalog.part.dart';
part 'messaging_channel_sheet_tile.part.dart';
part 'messaging_channel_permission_bar.part.dart';

Future<void> showMessagingChannelSheet(BuildContext context, WidgetRef ref) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return showNanoGlassWindow<void>(
    context: context,
    builder: (sheetContext) => Consumer(
      builder: (context, sheetRef, _) {
        final registry = sheetRef.watch(ruleRegistryProvider);
        final access = sheetRef.watch(notificationAccessProvider).valueOrNull;
        final hasAccess = access?.accessGranted == true;

        void setChannel(String packageName, bool enabled) {
          HapticFeedback.lightImpact();
          enabled
              ? registry.seedChannelRule(packageName)
              : registry.removeChannelRule(packageName);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Canales de mensajería',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                Platform.isAndroid
                    ? 'Selecciona las aplicaciones que Nano puede leer y responder automáticamente.'
                    : 'iOS no permite leer notificaciones de mensajería de otras aplicaciones.',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.60)
                      : const Color(0xFF64748B),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              if (Platform.isAndroid) ...[
                _MessagingChannelsCard(
                  registry: registry,
                  setChannel: setChannel,
                  isDark: isDark,
                ),
                const SizedBox(height: 6),
                Divider(
                  height: 1,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                ),
                const SizedBox(height: 10),
                _PermissionStatusBar(
                  hasAccess: hasAccess,
                  isDark: isDark,
                  onOpenSettings: () async {
                    Navigator.pop(sheetContext);
                    await ref
                        .read(notificationExecutorProvider)
                        .requestAccess();
                    ref.invalidate(notificationAccessProvider);
                  },
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
