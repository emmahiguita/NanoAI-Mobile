import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import '../../../engine/mcp/nano_phone_mcp_controller.dart';
import '../../automation_visual_theme.dart';

/// Tarjeta interactiva para controlar el servidor MCP local del teléfono (127.0.0.1:8765).
class NanoPhoneMcpCard extends ConsumerWidget {
  const NanoPhoneMcpCard({super.key, required this.visual});

  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(nanoPhoneMcpControllerProvider);
    final running = ctrl.isRunning;
    final statusColor = running ? const Color(0xFF10B981) : visual.textMuted;

    return GlassSurface(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      radius: 18,
      depth: 0.4,
      interactive: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                running ? Icons.podcasts_rounded : Icons.portable_wifi_off_rounded,
                color: running ? const Color(0xFF10B981) : visual.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Servidor MCP del Teléfono',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: visual.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Switch.adaptive(
                value: running,
                onChanged: ctrl.isBusy ? null : (_) => ctrl.toggle(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            running
                ? 'Activo en 127.0.0.1:${ctrl.port} · ${ctrl.toolCount} herramientas (agy, codex, opencode, Cursor)'
                : 'Detenido · Expón pantalla, apps, documentos, mate y lógica a clientes CLI externos.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: statusColor,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (ctrl.lastError != null) ...[
            const SizedBox(height: 6),
            Text(
              ctrl.lastError!,
              style: TextStyle(color: visual.resolvedColors.error, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: ctrl.token.isEmpty
                    ? null
                    : () => _copy(
                        context,
                        ctrl.buildClientConfigJson(),
                        'Configuración JSON MCP copiada.',
                      ),
                icon: const Icon(Icons.copy_all_rounded, size: 16),
                label: const Text('Copiar JSON MCP'),
              ),
              OutlinedButton.icon(
                onPressed: ctrl.token.isEmpty
                    ? null
                    : () => _copy(
                        context,
                        ctrl.token,
                        'Token Bearer copiado al portapapeles.',
                      ),
                icon: const Icon(Icons.key_rounded, size: 16),
                label: const Text('Copiar token'),
              ),
              TextButton.icon(
                onPressed: ctrl.isBusy ? null : ctrl.rotateToken,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Rotar token'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String value, String msg) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }
}
