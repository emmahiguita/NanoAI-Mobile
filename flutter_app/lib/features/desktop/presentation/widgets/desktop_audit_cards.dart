import 'package:flutter/material.dart';
import '../../../../core/services/package_service.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_optical_surface.dart';

/// Tarjeta con el estado real del rootfs/escritorio y acción de reparación.
class DesktopAuditStatusCard extends StatelessWidget {
  const DesktopAuditStatusCard({
    super.key,
    required this.status,
    required this.busy,
    required this.onInstallGraphical,
  });

  final DesktopStatus? status;
  final bool busy;
  final VoidCallback onInstallGraphical;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final text = status == null
        ? 'Leyendo estado real del runtime.'
        : status!.installed
        ? status!.graphicalExtras
              ? 'Rootfs y escritorio gráfico instalados. Stage: ${status!.stage}.'
              : 'Rootfs instalado, faltan extras gráficos. Stage: ${status!.stage}.'
        : 'Rootfs gráfico pendiente. Stage: ${status!.stage}.';

    return DesktopAuditInfoCard(
      title: 'Estado NanoAI',
      body: text,
      trailing: NanoOpticalSurface(
        borderRadius: NanoRadius.small,
        blurSigma: 10,
        borderStrength: 0.60,
        reflectionStrength: 0.40,
        accent: colors.accentSky,
        onTap: busy ? null : onInstallGraphical,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.build_rounded, size: 14, color: colors.accentSky),
            const SizedBox(width: 4),
            Text(
              busy ? 'Procesando' : 'Reparar',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta con el resumen de herramientas Kali/Rootfs disponibles.
class DesktopAuditKaliCard extends StatelessWidget {
  const DesktopAuditKaliCard({
    super.key,
    required this.installed,
    required this.summary,
    required this.missingCount,
  });

  final bool installed;
  final String summary;
  final int missingCount;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final badgeColor = installed ? colors.accentMint : colors.warning;
    return DesktopAuditInfoCard(
      title: 'Kali / Rootfs',
      body: missingCount == 0
          ? summary
          : '$summary. Faltan $missingCount herramientas auditadas.',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: badgeColor.withValues(alpha: 0.15),
          border: Border.all(color: badgeColor, width: 0.8),
        ),
        child: Text(
          installed ? 'INSTALADO' : 'NO INSTALADO',
          style: TextStyle(
            fontFamily: 'Inter',
            color: badgeColor,
            fontWeight: FontWeight.w600,
            fontSize: 10.5,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}

/// Superficie contenedora Liquid Glass reutilizable para tarjetas de auditoría.
class DesktopAuditInfoCard extends StatelessWidget {
  const DesktopAuditInfoCard({
    super.key,
    required this.title,
    this.body,
    this.bodyWidget,
    this.trailing,
  });

  final String title;
  final String? body;
  final Widget? bodyWidget;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 16,
      borderStrength: 0.70,
      reflectionStrength: 0.50,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          if (bodyWidget != null)
            bodyWidget!
          else
            Text(
              body ?? '',
              style: TextStyle(
                fontFamily: 'Inter',
                color: colors.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
        ],
      ),
    );
  }
}
