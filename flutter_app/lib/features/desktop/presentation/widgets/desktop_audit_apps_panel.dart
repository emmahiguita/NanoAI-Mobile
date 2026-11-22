import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_optical_surface.dart';
import 'desktop_audit_cards.dart';
import 'desktop_audit_models.dart';

/// Cuadrícula responsiva de aplicaciones gráficas del escritorio.
///
/// Calcula la altura de celda (`mainAxisExtent`) en función del `textScaler`
/// actual para evitar overflow tipográfico en escalas grandes de accesibilidad.
class DesktopAuditAppsPanel extends StatelessWidget {
  const DesktopAuditAppsPanel({
    super.key,
    required this.apps,
    required this.installedApps,
    required this.busy,
    required this.desktopReady,
    required this.graphicalReady,
    required this.onInstall,
    required this.onLaunch,
  });

  final List<DesktopAppSpec> apps;
  final Map<String, bool> installedApps;
  final bool busy;
  final bool desktopReady;
  final bool graphicalReady;
  final ValueChanged<String> onInstall;
  final ValueChanged<String> onLaunch;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final tileExtent = 88.0 * textScale;
    return DesktopAuditInfoCard(
      title: 'Apps del Escritorio',
      bodyWidget: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 560 ? 2 : 1;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: apps.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: tileExtent,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              final app = apps[index];
              return _DesktopAppTile(
                app: app,
                installed: installedApps[app.appId] == true,
                busy: busy,
                desktopReady: desktopReady,
                graphicalReady: graphicalReady,
                onInstall: onInstall,
                onLaunch: onLaunch,
              );
            },
          );
        },
      ),
    );
  }
}

class _DesktopAppTile extends StatelessWidget {
  const _DesktopAppTile({
    required this.app,
    required this.installed,
    required this.busy,
    required this.desktopReady,
    required this.graphicalReady,
    required this.onInstall,
    required this.onLaunch,
  });

  final DesktopAppSpec app;
  final bool installed;
  final bool busy;
  final bool desktopReady;
  final bool graphicalReady;
  final ValueChanged<String> onInstall;
  final ValueChanged<String> onLaunch;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final accent = installed ? colors.accentMint : colors.accentSky;
    return NanoOpticalSurface(
      borderRadius: NanoRadius.small,
      blurSigma: 12,
      borderStrength: 0.65,
      reflectionStrength: 0.45,
      accent: accent,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Icon(app.icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        app.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (installed) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.check_circle_rounded, size: 14, color: colors.accentMint),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  installed ? 'Instalado' : app.role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: installed ? colors.accentMint : colors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: installed ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (!installed)
            Semantics(
              label: 'Instalar paquete ${app.packageName}',
              button: true,
              child: IconButton(
                onPressed: busy ? null : () => onInstall(app.packageName),
                icon: const Icon(Icons.download_rounded, size: 20),
                color: colors.accentSky,
              ),
            ),
          Semantics(
            label: graphicalReady
                ? 'Abrir ${app.label}'
                : 'Instala el escritorio primero',
            button: true,
            child: IconButton(
              onPressed: busy || !desktopReady || !graphicalReady
                  ? null
                  : () => onLaunch(app.appId),
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
