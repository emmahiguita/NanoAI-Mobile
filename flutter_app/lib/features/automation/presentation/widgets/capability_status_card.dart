// capability_status_card.dart — Tarjeta factual de Permisos y Capacidades del Agente.
//
// QUÉ HACE:
// Muestra el estado real de los permisos críticos del dispositivo (Accesibilidad,
// Notificaciones, Linux, Shizuku) leídos del SystemGraph factual y permite activarlos
// o emparejar Shizuku con un toque.
//
// CÓMO FUNCIONA:
// Observa [systemGraphProvider], calcula qué capacidades requieren acción del usuario
// y delega el renderizado de cada fila a `capability_status_row.part.dart`.
//
// POR QUÉ:
// Conecta el estado factual del runtime con la Consola de Modo Desarrollador sin
// bordes de color ni simulaciones (< 200 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';

import '../../engine/agent_dependencies.dart' show systemGraphProvider;
import '../../engine/system/capability_availability.dart';
import '../../engine/system/device_permission_requester.dart';
import '../../engine/system/system_capability.dart';
import '../automation_visual_theme.dart';

part 'capability_status_row.part.dart';
part 'capability_summary_banner.part.dart';

class CapabilityStatusCard extends ConsumerWidget {
  const CapabilityStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final visual = AutomationVisual.of(context);
    final graph = ref.watch(systemGraphProvider).valueOrNull;

    final acc = graph?.availabilityOf(SystemCapability.observeAccessibility);
    final notif = graph?.availabilityOf(SystemCapability.readNotifications);
    final linux = graph?.availabilityOf(SystemCapability.linuxExecution);
    final shizuku = graph?.availabilityOf(SystemCapability.shizuku);

    final keyDone =
        (acc?.isAvailable ?? false) && (notif?.isAvailable ?? false);
    final keyMissing = [
      if (!(acc?.isAvailable ?? false)) 'Accesibilidad',
      if (!(notif?.isAvailable ?? false)) 'Notificaciones',
    ];
    final hasMissing =
        (acc != null && !acc.isAvailable) ||
        (notif != null && !notif.isAvailable) ||
        shizuku?.state == CapabilityAvailabilityKind.requiresUserEnablement;

    return AutomationSurfaceCard(
      padding: const EdgeInsets.all(NanoSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (visual.isDark ? Colors.white : Colors.black)
                      .withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_user_rounded,
                  size: 16,
                  color: visual.text,
                ),
              ),
              const SizedBox(width: NanoSpacing.sm),
              Expanded(
                child: Text(
                  'PERMISOS Y PUENTES DEL AGENTE',
                  style: TextStyle(
                    color: visual.text,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => ref.invalidate(systemGraphProvider),
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: visual.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: NanoSpacing.sm),
          if (graph != null && !keyDone) ...[
            _SummaryBanner(missing: keyMissing, colors: colors),
            const SizedBox(height: NanoSpacing.sm),
          ],
          _CapRow(
            label: 'Accesibilidad',
            description: 'Observar, tocar y escribir en pantalla',
            icon: Icons.accessibility_new_rounded,
            availability: acc,
            onActivate: () => _open(
              context,
              NanoRuntimeApi.instance.openAccessibilitySettings,
            ),
            colors: colors,
          ),
          _CapRow(
            label: 'Notificaciones',
            description: 'Leer y responder mensajes entrantes',
            icon: Icons.notifications_active_rounded,
            availability: notif,
            onActivate: () => _open(
              context,
              NanoRuntimeApi.instance.openNotificationAccessSettings,
            ),
            colors: colors,
          ),
          _CapRow(
            label: 'Linux Sandbox',
            description: 'Ejecutar comandos y binarios locales',
            icon: Icons.terminal_rounded,
            availability: linux,
            colors: colors,
          ),
          _CapRow(
            label: 'Shizuku / ADB Privilegiado',
            description: 'Flasheador APK, paquetes y control avanzado',
            icon: Icons.bolt_rounded,
            availability: shizuku,
            onActivate: () async {
              await _open(
                context,
                NanoRuntimeApi.instance.shizukuRequestPermission,
              );
              ref.invalidate(systemGraphProvider);
            },
            colors: colors,
          ),
          if (hasMissing) ...[
            const SizedBox(height: NanoSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: graph == null
                    ? null
                    : () async {
                        await const DevicePermissionRequester()
                            .requestAllMissing(graph);
                        if (context.mounted) {
                          ref.invalidate(systemGraphProvider);
                        }
                      },
                icon: const Icon(Icons.shield_outlined, size: 18),
                label: const Text('Solicitar todos los permisos'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    Future<bool> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el ajuste.')),
        );
      }
    }
  }
}
