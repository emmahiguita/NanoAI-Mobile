// model_storage_summary_card.dart — Sección abierta de almacenamiento, escaneo e importación SD.
// QUÉ HACE: Muestra espacio ocupado y acciones para escanear o importar .gguf sin contenedor card.
// CÓMO FUNCIONA: Filas abiertas con micro-squircles y separadores finos 1px / devicePixelRatio.
// POR QUÉ: Unifica el diseño limpio sin cards de Inicio y Modelos (< 140 líneas).
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

class ModelStorageSummaryCard extends StatelessWidget {
  final double totalInstalledGb;
  final int totalInstalledCount;
  final bool isScanning;
  final String? downloadDir;
  final VoidCallback onScan;
  final VoidCallback onPickDownloadDir;
  final VoidCallback onImportFromSd;

  const ModelStorageSummaryCard({
    super.key,
    required this.totalInstalledGb,
    required this.totalInstalledCount,
    required this.isScanning,
    required this.downloadDir,
    required this.onScan,
    required this.onPickDownloadDir,
    required this.onImportFromSd,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StorageActionRow(
          colors: colors,
          icon: CupertinoIcons.search,
          title: 'Almacenamiento',
          subtitle:
              '$totalInstalledCount ${totalInstalledCount == 1 ? 'instalado' : 'instalados'} · ${totalInstalledGb.toStringAsFixed(1)} GB ocupados',
          trailing: isScanning
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  'Escanear',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
          onTap: isScanning ? null : onScan,
        ),
        Divider(
          height: dividerThickness,
          thickness: dividerThickness,
          indent: 44,
          endIndent: 4,
          color: dividerColor,
        ),
        _StorageActionRow(
          colors: colors,
          icon: CupertinoIcons.folder,
          title: 'Importar desde almacenamiento',
          subtitle: 'Abre archivos .gguf locales sin duplicar espacio',
          trailing: Icon(
            CupertinoIcons.chevron_right,
            size: 14,
            color: colors.onSurfaceVariant.withValues(alpha: 0.60),
          ),
          onTap: onImportFromSd,
        ),
        Divider(
          height: dividerThickness,
          thickness: dividerThickness,
          indent: 44,
          endIndent: 4,
          color: dividerColor,
        ),
        _StorageActionRow(
          colors: colors,
          icon: CupertinoIcons.arrow_down_to_line,
          title: 'Carpeta de descargas',
          subtitle: downloadDir ?? 'Predeterminada (almacenamiento interno)',
          trailing: Text(
            'Cambiar',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.primary,
            ),
          ),
          onTap: onPickDownloadDir,
        ),
        Divider(
          height: dividerThickness,
          thickness: dividerThickness,
          indent: 44,
          endIndent: 4,
          color: dividerColor,
        ),
      ],
    );
  }
}

class _StorageActionRow extends StatelessWidget {
  const _StorageActionRow({
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final NanoColors colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 28,
                child: Center(
                  child: Icon(icon, size: 20, color: colors.onSurface),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
