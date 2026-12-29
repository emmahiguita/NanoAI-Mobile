part of 'browser_downloads_sheet.dart';

// browser_download_tile.part.dart — Tarjeta individual del Gestor de Descargas.
//
// QUÉ HACE:
// Renderiza el progreso o resultado verificado (tamaño, SHA-256 corto, nivel de riesgo)
// y ejecuta las acciones de compartir/abrir, copiar enlace de origen y eliminar archivo.
//
// CÓMO FUNCIONA:
// Verifica `record.existsOnDisk` antes de invocar `SharePlus` y borra el archivo físico al eliminar.
//
// POR QUÉ EXISTE:
// Mantiene `browser_downloads_sheet.dart` limpio y por debajo de 200 líneas (SRP).

class _BrowserDownloadTile extends ConsumerWidget {
  const _BrowserDownloadTile({required this.record, this.onPlayAudio});

  final BrowserDownloadRecord record;
  final ValueChanged<BrowserDownloadRecord>? onPlayAudio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDownloading = record.status == BrowserDownloadStatus.downloading;
    final isFailed = record.status == BrowserDownloadStatus.failed;
    final isDesktop =
        Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    final badge = _riskBadge(record, isDark: isDark);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (BrowserAudioTrack.extractYoutubeVideoId(record.sourceUrl) case final vid?)
                BrowserAudioArtworkView(size: 38, borderRadius: 9, videoId: vid, cacheWidth: 120)
              else
                Icon(_leadingIcon(record), color: badge.color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(record.filename, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurface, fontSize: 13.5, fontWeight: FontWeight.w600)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: badge.color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                child: Text(badge.label, style: TextStyle(color: badge.color, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_subtitleText(record), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5)),
          if (isDownloading) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: record.progressFraction, backgroundColor: scheme.surfaceContainerHighest, color: scheme.primary, minHeight: 4, borderRadius: BorderRadius.circular(4)),
          ] else ...[
            const SizedBox(height: 8),
            // Wrap evita overflow horizontal en pantallas estrechas o fuente ampliada.
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  if (!isFailed) ...[
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                      onPressed: () => _playOrOpen(context),
                      icon: Icon(record.mimeType.startsWith('audio/') || record.mimeType.startsWith('video/') ? CupertinoIcons.play_fill : CupertinoIcons.doc_text, size: 13),
                      label: Text(record.mimeType.startsWith('audio/') || record.mimeType.startsWith('video/') ? 'Reproducir' : 'Abrir', style: const TextStyle(fontSize: 12)),
                    ),
                    TextButton.icon(
                      onPressed: () => _shareOrOpen(context),
                      icon: Icon(isDesktop ? CupertinoIcons.folder_open : CupertinoIcons.share, size: 14, color: scheme.primary),
                      label: Text(isDesktop ? 'Carpeta' : 'Compartir', style: TextStyle(color: scheme.primary, fontSize: 12)),
                    ),
                  ],
                  if (record.sourceUrl.isNotEmpty && !record.sourceUrl.startsWith('data:'))
                    IconButton(
                      tooltip: 'Copiar origen',
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: record.sourceUrl));
                        if (context.mounted) BrowserDialogHelper.showFeedback(context, '📋 Origen copiado');
                      },
                      icon: Icon(CupertinoIcons.doc_on_doc, size: 16, color: scheme.onSurfaceVariant),
                    ),
                  IconButton(
                    tooltip: 'Eliminar archivo y registro',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      if (await _confirmDeleteDownload(context, record.filename)) {
                        await ref.read(browserDownloadsProvider.notifier).removeEntry(record.id, deleteFile: true);
                      }
                    },
                    icon: Icon(CupertinoIcons.delete, size: 16, color: scheme.error),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Reproduce audio en línea (Media3) dentro de Descargas o vídeo en el visor nativo.
  Future<void> _playOrOpen(BuildContext context) async {
    if (BrowserAudioTrack.isAudioDownload(record) && onPlayAudio != null) {
      HapticFeedback.selectionClick();
      onPlayAudio!(record);
      return;
    }
    final ok = await BrowserMediaResolver.openMediaFile(record.savedPath, record.mimeType);
    if (!ok && context.mounted) {
      BrowserDialogHelper.showFeedback(context, 'No se pudo abrir el reproductor para este archivo');
    }
  }

  /// Abre la ubicación en escritorio o invoca la hoja nativa de compartir en móvil.
  Future<void> _shareOrOpen(BuildContext context) async {
    final isContent = record.savedPath.startsWith('content://');
    if (!isContent && !record.existsOnDisk) {
      BrowserDialogHelper.showFeedback(context, 'El archivo local ya no está disponible');
      return;
    }
    if (isContent) {
      await _playOrOpen(context);
      return;
    }
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      await DesktopFileLauncher.revealFile(record.savedPath);
      return;
    }
    final box = context.findRenderObject();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(record.savedPath, mimeType: record.mimeType)],
        sharePositionOrigin: box is RenderBox && box.hasSize
            ? box.localToGlobal(Offset.zero) & box.size
            : const Rect.fromLTWH(1, 1, 1, 1),
      ),
    );
  }

  static IconData _leadingIcon(BrowserDownloadRecord r) => switch (r.status) {
    BrowserDownloadStatus.downloading => CupertinoIcons.arrow_down_circle,
    BrowserDownloadStatus.failed => CupertinoIcons.exclamationmark_triangle_fill,
    BrowserDownloadStatus.completed => CupertinoIcons.checkmark_seal_fill,
  };

  static ({String label, Color color}) _riskBadge(BrowserDownloadRecord r, {required bool isDark}) {
    if (r.status == BrowserDownloadStatus.downloading) {
      return (label: 'EN CURSO', color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1));
    }
    if (r.status == BrowserDownloadStatus.failed) {
      return (label: 'FALLIDA', color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C));
    }
    return switch (r.riskLevel) {
      DownloadRiskLevel.critical || DownloadRiskLevel.high =>
        (label: 'RIESGO ALTO', color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C)),
      DownloadRiskLevel.medium => (label: 'REVISADO', color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309)),
      DownloadRiskLevel.low => (label: 'VERIFICADO', color: isDark ? const Color(0xFF34D399) : const Color(0xFF047857)),
    };
  }

  static String _subtitleText(BrowserDownloadRecord r) {
    if (r.status == BrowserDownloadStatus.failed) {
      return r.errorMessage ?? 'No se completó la descarga';
    }
    if (r.status == BrowserDownloadStatus.downloading) {
      return '${r.formattedSize} · Descargando e inspeccionando…';
    }
    final folder = r.savedPath.startsWith('content://media/external/audio')
        ? 'Music/NanoAI'
        : (r.savedPath.startsWith('content://') ? 'Download/NanoAI/Videos' : '');
    final loc = folder.isNotEmpty ? ' · $folder' : '';
    final sha = r.sha256.isNotEmpty ? ' · SHA-256 ${r.shortSha256}' : '';
    return '${r.formattedSize}$loc · ${r.mimeType}$sha';
  }
}
