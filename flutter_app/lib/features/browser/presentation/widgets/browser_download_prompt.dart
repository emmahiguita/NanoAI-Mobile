// browser_download_prompt.dart — Flujo interactivo de descarga e inspección en Nano Browser.
//
// QUÉ HACE:
// Solicita confirmación del usuario, descarga archivos `http`, `https`, `blob` y `data` hacia
// la carpeta persistente `nano_downloads`, ejecuta [BrowserDownloadGuard.inspect] y registra
// el ciclo completo en [BrowserDownloadsNotifier].
//
// CÓMO FUNCIONA:
// Si el usuario rechaza un archivo sospechoso en [BrowserDownloadRiskDialog], borra la copia
// local de inmediato; si lo aprueba, lo conserva en Descargas y ofrece compartirlo/abrirlo.
//
// POR QUÉ EXISTE:
// Unifica seguridad anti-malware, persistencia real y soporte de exportaciones JS (< 195 líneas).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/widgets/nano_notice.dart';
import '../../application/browser_downloads_notifier.dart';
import '../../infrastructure/browser_blob_data_downloader.dart';
import '../../infrastructure/browser_download_guard.dart';
import '../../infrastructure/browser_http_download.dart';
import 'browser_download_risk_dialog.dart';

abstract final class BrowserDownloadPrompt {
  /// Descarga, inspecciona y registra el archivo en el Gestor de Descargas de Nano.
  static Future<void> show({
    required BuildContext context,
    required WidgetRef ref,
    required InAppWebViewController controller,
    required DownloadStartRequest request,
    required Uri? page,
    required bool useBrowserCookies,
    required bool Function(Uri) allows,
    required bool Function() isAlive,
  }) async {
    final uri = request.url.uriValue;
    final scheme = uri.scheme.toLowerCase();
    final directory = await BrowserBlobDataDownloader.ensureDownloadsDirectory();
    if (!context.mounted || !isAlive()) return;
    final name = BrowserBlobDataDownloader.uniqueSafeFilename(
      directory,
      request.suggestedFilename ??
          (scheme == 'http' || scheme == 'https' ? uri.pathSegments.lastOrNull : null),
      mimeType: request.mimeType,
    );
    final originLabel = uri.host.isNotEmpty
        ? uri.host
        : (page?.host.isNotEmpty == true ? '${page!.host} ($scheme:)' : '$scheme:');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Descargar y verificar archivo'),
        content: Text(
          '$name\n$originLabel\n\nNano Download Guard verificará SHA-256, tipo real y seguridad antes de guardarlo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Descargar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted || !isAlive()) return;

    final downloads = ref.read(browserDownloadsProvider.notifier);
    final sourceLabel = (scheme == 'data') ? 'data:${request.mimeType ?? 'inline'}' : uri.toString();
    final downloadId = downloads.startDownload(
      filename: name,
      sourceUrl: sourceLabel,
      mimeType: request.mimeType ?? '',
    );
    final progress = NanoNotice.progress(
      context,
      title: 'Descargando y verificando',
      message: name,
    );

    File? savedFile;
    try {
      var declaredMime = request.mimeType ?? '';
      if (scheme == 'data') {
        final res = await BrowserBlobDataDownloader.saveDataUri(
          uri: uri,
          directory: directory,
          suggestedFilename: name,
        );
        savedFile = res.file;
        declaredMime = res.mimeType;
      } else if (scheme == 'blob') {
        final res = await BrowserBlobDataDownloader.saveBlobUri(
          controller: controller,
          blobUri: uri,
          directory: directory,
          suggestedFilename: name,
          isAlive: isAlive,
        );
        savedFile = res.file;
        declaredMime = res.mimeType;
      } else {
        savedFile = await BrowserHttpDownload.save(
          uri: uri,
          page: page,
          directory: directory,
          name: name,
          allows: allows,
          isAlive: isAlive,
          useBrowserCookies: useBrowserCookies,
          userAgent: request.userAgent,
          onProgress: (received, total) => downloads.updateProgress(
            downloadId,
            receivedBytes: received,
            totalBytes: total,
          ),
        );
      }

      final report = await BrowserDownloadGuard.inspect(
        file: savedFile,
        declaredMime: declaredMime,
        sourceUrl: sourceLabel,
      );
      progress.dismiss();
      if (!context.mounted || !isAlive()) {
        if (report.riskLevel == DownloadRiskLevel.low) {
          downloads.completeDownload(downloadId, report);
        } else {
          if (await savedFile.exists()) await savedFile.delete();
          downloads.failDownload(
            downloadId,
            'Descarga cancelada: requiere revisión de seguridad',
          );
        }
        return;
      }
      final approved = await BrowserDownloadRiskDialog.show(
        context: context,
        report: report,
      );
      if (!approved) {
        if (await savedFile.exists()) await savedFile.delete();
        downloads.failDownload(downloadId, 'Rechazado en inspección de seguridad');
        return;
      }
      downloads.completeDownload(downloadId, report);
      if (!context.mounted || !isAlive()) return;
      NanoNotice.success(context, title: 'Guardado en Descargas', message: report.filename);
      // En escritorio el archivo queda persistido en nano_downloads sin abrir diálogo móvil de compartir.
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) return;
      final box = context.findRenderObject();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(savedFile.path, mimeType: report.realMime)],
          sharePositionOrigin: box is RenderBox && box.hasSize
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(1, 1, 1, 1),
        ),
      );
    } catch (error) {
      progress.dismiss();
      if (savedFile != null && await savedFile.exists()) {
        try {
          await savedFile.delete();
        } on FileSystemException {
          // Ignora si el sistema liberó el archivo antes de borrarlo.
        }
      }
      final detail = error is HttpException ? error.message : 'Inténtalo de nuevo.';
      downloads.failDownload(downloadId, detail);
      if (context.mounted && isAlive()) {
        NanoNotice.error(
          context,
          title: 'No se completó la descarga',
          message: '$name · $detail',
        );
      }
    }
  }
}
