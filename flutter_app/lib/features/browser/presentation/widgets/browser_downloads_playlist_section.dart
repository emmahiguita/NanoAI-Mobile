part of 'browser_downloads_sheet.dart';

// browser_downloads_playlist_section.dart — Filtros, resumen y lista musical de Descargas.
//
// QUÉ HACE:
// Renderiza la tira de filtros (`Todas`/`Descargadas`/`Offline`) + orden (`Recientes`/`A–Z`/`Tamaño`),
// el resumen de biblioteca (`N pistas · X.X MB`), botones rápidos *Reproducir todo* / *Aleatorio*,
// las filas [BrowserDownloadsPlaylistTile] y los estados vacíos de ambas pestañas.
//
// CÓMO FUNCIONA:
// Escucha [BrowserAudioPlaylistController.state] para resaltar la pista activa y delega acciones
// de importar, compartir, encolar y eliminar.
//
// POR QUÉ EXISTE:
// Mantiene `browser_downloads_sheet.dart` por debajo de 195 líneas (SRP).

class _PlaylistSection extends StatelessWidget {
  const _PlaylistSection({
    super.key,
    required this.tracks, required this.allCount, required this.offlineCount, required this.query,
    required this.filter, required this.sort, required this.categoryView, required this.selectedGroup,
    required this.onFilterChanged, required this.onSortChanged, required this.onCategoryViewChanged,
    required this.onSelectGroup, required this.onDelete,
  });

  final List<BrowserAudioTrack> tracks;
  final int allCount, offlineCount;
  final String query;
  final BrowserAudioFilter filter;
  final BrowserAudioSort sort;
  final BrowserMusicCategoryView categoryView;
  final String? selectedGroup;
  final ValueChanged<BrowserAudioFilter> onFilterChanged;
  final ValueChanged<BrowserAudioSort> onSortChanged;
  final ValueChanged<BrowserMusicCategoryView> onCategoryViewChanged;
  final ValueChanged<String?> onSelectGroup;
  final ValueChanged<BrowserAudioTrack> onDelete;

  static Future<void> _shareTrack(BuildContext context, BrowserAudioTrack track) async {
    final path = track.downloadRecord?.savedPath ?? track.uri.toFilePath();
    if (path.startsWith('content://')) { await BrowserMediaResolver.openMediaFile(path, track.mimeType); return; }
    if (!File(path).existsSync()) { BrowserDialogHelper.showFeedback(context, 'El archivo local ya no está disponible'); return; }
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) { await DesktopFileLauncher.revealFile(path); return; }
    final box = context.findRenderObject();
    await SharePlus.instance.share(ShareParams(
      files: [XFile(path, mimeType: track.mimeType)],
      sharePositionOrigin: box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : const Rect.fromLTWH(1, 1, 1, 1),
    ));
  }

  static String _sortLabel(BrowserAudioSort s) => switch (s) {
    BrowserAudioSort.recent => 'Recientes',
    BrowserAudioSort.titleAsc => 'A–Z',
    BrowserAudioSort.largest => 'Tamaño',
  };

  String _groupKeyOf(BrowserAudioTrack t) => switch (categoryView) {
    BrowserMusicCategoryView.genres => t.genre,
    BrowserMusicCategoryView.artists => (t.artist ?? '').trim().isNotEmpty ? t.artist!.trim() : 'Artista desconocido',
    BrowserMusicCategoryView.folders => t.folder,
    BrowserMusicCategoryView.songs => 'Todas',
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visible = (selectedGroup != null && categoryView != BrowserMusicCategoryView.songs)
        ? tracks.where((t) => _groupKeyOf(t) == selectedGroup).toList(growable: false)
        : tracks;
    final showGroups = categoryView != BrowserMusicCategoryView.songs && selectedGroup == null && query.isEmpty;
    final totalBytes = visible.fold<int>(0, (sum, t) => sum + t.sizeBytes);
    final summary = '${visible.length} ${visible.length == 1 ? "pista" : "pistas"} · ${BrowserAudioTrack.formatBytes(totalBytes)}'
        '${offlineCount > 0 ? " · $offlineCount offline" : ""}';

    return Column(
      children: [
        if (allCount > 0)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final (v, label) in const [
                  (BrowserMusicCategoryView.songs, 'Canciones'),
                  (BrowserMusicCategoryView.genres, 'Géneros'),
                  (BrowserMusicCategoryView.artists, 'Artistas'),
                  (BrowserMusicCategoryView.folders, 'Carpetas'),
                ]) ...[
                  FilterChip(
                    selected: categoryView == v && filter == BrowserAudioFilter.all,
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) { onFilterChanged(BrowserAudioFilter.all); onCategoryViewChanged(v); },
                  ),
                  const SizedBox(width: 6),
                ],
                FilterChip(
                  selected: filter == BrowserAudioFilter.offline,
                  label: const Text('Offline', style: TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => onFilterChanged(filter == BrowserAudioFilter.offline ? BrowserAudioFilter.all : BrowserAudioFilter.offline),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  avatar: const Icon(Icons.sort_rounded, size: 15),
                  label: Text(_sortLabel(sort), style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onSortChanged(BrowserAudioSort.values[(sort.index + 1) % BrowserAudioSort.values.length]),
                ),
              ],
            ),
          ),
        if (selectedGroup != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.arrow_back_rounded, size: 15),
                  label: Text(selectedGroup!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onSelectGroup(null),
                ),
              ],
            ),
          ),
        Expanded(
          child: showGroups && visible.isNotEmpty
              ? BrowserDownloadsMusicGroups(tracks: visible, mode: categoryView, onOpenGroup: onSelectGroup)
              : visible.isEmpty
              ? BrowserDownloadsEmptyView(query: query, isMusic: true)
              : ValueListenableBuilder<BrowserAudioPlayerState>(
                  valueListenable: BrowserAudioPlaylistController.state,
                  builder: (context, s, _) => ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    itemCount: visible.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      if (i == 0) {
                        return Row(
                          children: [
                            Expanded(child: Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600))),
                            if (visible.length > 1) ...[
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
                                onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.playQueue(visible, 0); },
                                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                label: const Text('Todo', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 6),
                              IconButton.outlined(
                                tooltip: 'Aleatorio',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  if (!s.shuffle) BrowserAudioPlaylistController.toggleShuffle();
                                  final startIdx = DateTime.now().microsecondsSinceEpoch % visible.length;
                                  BrowserAudioPlaylistController.playQueue(visible, startIdx);
                                },
                                icon: const Icon(Icons.shuffle_rounded, size: 16),
                              ),
                            ],
                          ],
                        );
                      }
                      final idx = i - 1;
                      final track = visible[idx];
                      final active = s.current?.id == track.id;
                      return BrowserDownloadsPlaylistTile(
                        track: track, index: idx, isActive: active, isPlaying: active && s.playing,
                        onTap: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.playQueue(visible, idx); },
                        onQueueNext: () async {
                          await BrowserAudioPlaylistController.enqueueNext(track);
                          if (ctx.mounted) BrowserDialogHelper.showFeedback(ctx, 'En cola: "${track.title}"');
                        },
                        onShare: () => _shareTrack(ctx, track),
                        onDelete: () => onDelete(track),
                        onCopySource: track.downloadRecord?.sourceUrl.isNotEmpty == true && !track.downloadRecord!.sourceUrl.startsWith('data:')
                            ? () async { await Clipboard.setData(ClipboardData(text: track.downloadRecord!.sourceUrl)); if (ctx.mounted) BrowserDialogHelper.showFeedback(ctx, '📋 Origen copiado'); }
                            : null,
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
