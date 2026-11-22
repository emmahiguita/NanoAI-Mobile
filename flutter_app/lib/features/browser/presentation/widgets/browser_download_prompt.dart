import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/widgets/nano_notice.dart';
import '../../infrastructure/browser_download_guard.dart';
import '../../infrastructure/browser_http_download.dart';
import 'browser_download_risk_dialog.dart';

/// Pide autorización, descarga a un temporal protegido, inspecciona (SHA-256, MIME real,
/// manifiesto/firma APK en Android) y presenta Nano Download Guard antes de compartir/abrir.
abstract final class BrowserDownloadPrompt {
  /// Mantiene el archivo disponible hasta que termine la inspección y la hoja de compartir.
  static Future<void> show({
    required BuildContext context,
    required DownloadStartRequest request,
    required Uri? page,
    required bool useBrowserCookies,
    required bool Function(Uri) allows,
    required bool Function() isAlive,
  }) async {
    final uri = request.url.uriValue;
    final name = _safeName(
      request.suggestedFilename ?? uri.pathSegments.lastOrNull,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Descargar y verificar archivo'),
        content: Text('$name\n${uri.host}\n\nNano Download Guard verificará SHA-256, tipo real y seguridad antes de abrirlo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Descargar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted || !isAlive()) return;
    final progress = NanoNotice.progress(
      context,
      title: 'Descargando y verificando',
      message: name,
    );
    Directory? directory;
    try {
      directory = await (await getTemporaryDirectory()).createTemp(
        'nano_download_',
      );
      final file = await BrowserHttpDownload.save(
        uri: uri,
        page: page,
        directory: directory,
        name: name,
        allows: allows,
        isAlive: isAlive,
        useBrowserCookies: useBrowserCookies,
        userAgent: request.userAgent,
      );
      final report = await BrowserDownloadGuard.inspect(
        file: file,
        declaredMime: request.mimeType ?? '',
        sourceUrl: uri.toString(),
      );
      progress.dismiss();
      if (!context.mounted || !isAlive()) return;
      final approved = await BrowserDownloadRiskDialog.show(
        context: context,
        report: report,
      );
      if (!approved || !context.mounted || !isAlive()) return;
      NanoNotice.success(context, title: 'Inspección completada', message: name);
      final box = context.findRenderObject();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: report.realMime)],
          sharePositionOrigin: box is RenderBox && box.hasSize
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(1, 1, 1, 1),
        ),
      );
    } catch (error) {
      progress.dismiss();
      if (context.mounted && isAlive()) {
        final detail = error is HttpException
            ? error.message
            : 'Inténtalo de nuevo.';
        NanoNotice.error(
          context,
          title: 'No se completó la descarga',
          message: '$name · $detail',
        );
      }
    } finally {
      if (directory != null) {
        try {
          await directory.delete(recursive: true);
        } on FileSystemException {
          // El sistema puede haber limpiado el temporal al cerrar la hoja.
        }
      }
    }
  }

  /// Usa un nombre local único por carpeta y elimina separadores y controles.
  static String _safeName(String? suggested) {
    final safe = (suggested ?? '')
        .replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_')
        .trim();
    if (safe.isEmpty || safe == '.' || safe == '..') return 'descarga';
    if (safe.runes.length <= 60) return safe;
    return String.fromCharCodes(safe.runes.take(60));
  }
}
