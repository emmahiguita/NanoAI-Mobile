import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../infrastructure/browser_download_guard.dart';

/// Hoja de reporte de seguridad de Nano Download Guard previa a abrir o compartir una descarga.
///
/// QUÉ HACE:
/// - Muestra nivel de riesgo (`Bajo` / `Medio` / `Alto` / `Crítico`), tamaño, SHA-256,
///   MIME declarado vs MIME real y alertas detectadas.
/// - Para APKs muestra paquete, versión, permisos de alto riesgo y huella del certificado.
class BrowserDownloadRiskDialog {
  const BrowserDownloadRiskDialog._();

  /// Retorna `true` si el usuario decide continuar (compartir/abrir) tras revisar el reporte.
  static Future<bool> show({
    required BuildContext context,
    required BrowserDownloadInspectionReport report,
  }) async {
    if (!context.mounted) return false;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final riskColor = switch (report.riskLevel) {
      DownloadRiskLevel.low => Colors.green,
      DownloadRiskLevel.medium => Colors.orange,
      DownloadRiskLevel.high => scheme.error,
      DownloadRiskLevel.critical => Colors.red.shade900,
    };
    final riskText = switch (report.riskLevel) {
      DownloadRiskLevel.low => 'Riesgo Bajo',
      DownloadRiskLevel.medium => 'Riesgo Medio',
      DownloadRiskLevel.high => 'Riesgo Alto',
      DownloadRiskLevel.critical => 'Riesgo Crítico',
    };

    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              report.riskLevel == DownloadRiskLevel.low
                  ? CupertinoIcons.checkmark_shield_fill
                  : CupertinoIcons.exclamationmark_shield_fill,
              color: riskColor,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Nano Download Guard · $riskText',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row('Archivo', report.filename),
              _row('Tamaño', report.formattedSize),
              _row('MIME real', report.realMime),
              if (report.declaredMime.isNotEmpty)
                _row('MIME declarado', report.declaredMime),
              _row('SHA-256', report.shortSha256),
              if (report.isApk) ...[
                const Divider(height: 18),
                Text(
                  'Inspección de paquete APK',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                if (report.apkPackageName?.isNotEmpty == true)
                  _row('Paquete', report.apkPackageName!),
                if (report.apkVersionName?.isNotEmpty == true)
                  _row('Versión', report.apkVersionName!),
                if (report.apkCertSha256.isNotEmpty)
                  _row(
                    'Certificado',
                    report.apkCertSha256.first.length > 23
                        ? '${report.apkCertSha256.first.substring(0, 23)}…'
                        : report.apkCertSha256.first,
                  ),
                if (report.apkDangerousPermissions.isNotEmpty)
                  _row(
                    'Permisos críticos',
                    report.apkDangerousPermissions.join(', '),
                  ),
              ],
              if (report.warnings.isNotEmpty) ...[
                const Divider(height: 18),
                for (final w in report.warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• $w',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: riskColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Descartar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Compartir archivo'),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  static Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 12.5, color: Colors.grey),
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: value),
            ],
          ),
        ),
      );
}
