import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';

/// Muestra los estados clave del entorno en badges ópticos.
class DesktopStatusBadges extends StatelessWidget {
  final NanoColors colors;
  final bool rootfsReady;
  final bool vncReady;
  final int port;
  final String formattedTime;
  final bool busy;

  const DesktopStatusBadges({
    super.key,
    required this.colors,
    required this.rootfsReady,
    required this.vncReady,
    required this.port,
    required this.formattedTime,
    required this.busy,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _BadgeItem(
            label: 'Entorno Linux',
            value: rootfsReady ? 'Configurado' : 'Pendiente',
            ok: rootfsReady,
            icon: Icons.folder_zip_rounded,
            colors: colors,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _BadgeItem(
            label: busy ? 'Tiempo' : 'Servidor Xvnc',
            value: busy
                ? formattedTime
                : (vncReady ? 'Puerto $port' : 'Detenido'),
            ok: vncReady || busy,
            icon: busy ? Icons.timer_rounded : Icons.dns_rounded,
            colors: colors,
          ),
        ),
      ],
    );
  }
}

class _BadgeItem extends StatelessWidget {
  final String label;
  final String value;
  final bool ok;
  final IconData icon;
  final NanoColors colors;

  const _BadgeItem({
    required this.label,
    required this.value,
    required this.ok,
    required this.icon,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = ok ? colors.accentMint : colors.textSecondary;

    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 14,
      borderStrength: 0.50,
      reflectionStrength: 0.30,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: statusColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
