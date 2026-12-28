// browser_downloads_files_section.dart
//
// QUÉ HACE:
// Presenta la pestaña Archivos de Descargas con filtros por tipo (`Todos`, `Docs/PDF`,
// `Imágenes`, `Videos`, `Otros`), resumen de espacio ocupado y tarjetas limpias.
//
// CÓMO FUNCIONA:
// Clasifica cada [BrowserDownloadRecord] por MIME/extensión y renderiza la lista o el
// estado vacío compartido [BrowserDownloadsEmptyView].
//
// POR QUÉ EXISTE:
// Da a la pestaña Archivos la misma organización profesional que la pestaña Música
// manteniendo `browser_downloads_sheet.dart` estrictamente < 180 líneas (SRP).

part of 'browser_downloads_sheet.dart';

/// Solicita confirmación antes de eliminar un archivo descargado del disco.
Future<bool> _confirmDeleteDownload(BuildContext context, String filename) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar archivo?'),
        content: Text('Se eliminará «$filename» del dispositivo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    ) == true;

enum _DownloadFileCategory { all, docs, images, videos, other }

class _FilesSection extends StatefulWidget {
  const _FilesSection({
    super.key,
    required this.records,
    required this.query,
    required this.onPlayAudio,
  });

  final List<BrowserDownloadRecord> records;
  final String query;
  final ValueChanged<BrowserDownloadRecord> onPlayAudio;

  @override
  State<_FilesSection> createState() => _FilesSectionState();
}

class _FilesSectionState extends State<_FilesSection> {
  _DownloadFileCategory _cat = _DownloadFileCategory.all;

  static _DownloadFileCategory _classify(BrowserDownloadRecord r) {
    final m = r.mimeType.toLowerCase();
    final n = r.filename.toLowerCase();
    if (m.startsWith('image/') || RegExp(r'\.(png|jpe?g|webp|gif|svg)$').hasMatch(n)) {
      return _DownloadFileCategory.images;
    }
    if (m.startsWith('video/') || RegExp(r'\.(mp4|mkv|webm|mov)$').hasMatch(n)) {
      return _DownloadFileCategory.videos;
    }
    if (m.contains('pdf') || m.contains('document') || m.contains('sheet') || m.contains('text/') ||
        RegExp(r'\.(pdf|docx?|xlsx?|csv|pptx?|txt|md)$').hasMatch(n)) {
      return _DownloadFileCategory.docs;
    }
    return _DownloadFileCategory.other;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visible = _cat == _DownloadFileCategory.all
        ? widget.records
        : widget.records.where((r) => _classify(r) == _cat).toList(growable: false);
    final totalBytes = visible.fold<int>(
      0,
      (sum, r) => sum + (r.sizeBytes > 0 ? r.sizeBytes : r.receivedBytes),
    );
    final summary =
        '${visible.length} ${visible.length == 1 ? "archivo" : "archivos"} · ${BrowserAudioTrack.formatBytes(totalBytes)}';

    return Column(
      children: [
        if (widget.records.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final (c, label) in const [
                  (_DownloadFileCategory.all, 'Todos'),
                  (_DownloadFileCategory.docs, 'Docs / PDF'),
                  (_DownloadFileCategory.images, 'Imágenes'),
                  (_DownloadFileCategory.videos, 'Videos'),
                  (_DownloadFileCategory.other, 'Otros'),
                ]) ...[
                  FilterChip(
                    selected: _cat == c,
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _cat = c),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        Expanded(
          child: visible.isEmpty
              ? BrowserDownloadsEmptyView(query: widget.query, isMusic: false)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: visible.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return Text(
                        summary,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }
                    return _BrowserDownloadTile(
                      record: visible[i - 1],
                      onPlayAudio: widget.onPlayAudio,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
