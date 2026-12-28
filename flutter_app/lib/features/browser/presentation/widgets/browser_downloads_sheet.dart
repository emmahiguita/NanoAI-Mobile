// browser_downloads_sheet.dart — Gestor de Descargas con Playlist MP3, Importación y Reproductor.
//
// QUÉ HACE:
// Unifica en una sola hoja modal Material 3 Expressive las descargas verificadas, `MediaStore`
// (`Music/NanoAI`), pistas cacheadas offline (0 datos) e importación directa de MP3 locales con
// búsqueda, filtros, ordenamiento y mini-reproductor expandible Media3.
//
// CÓMO FUNCIONA:
// Escucha `browserDownloadsProvider`, `BrowserOfflineMusicCache.cachedVideoIds` y
// `BrowserMusicHistoryStore.entries`, respeta insets de teclado y delega las vistas a
// `browser_downloads_playlist_section.dart` y `browser_downloads_player_card.dart`.
//
// POR QUÉ EXISTE:
// Permite gestionar, importar y reproducir audio local al 100% dentro de Descargas (< 195L).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/services/desktop_file_launcher.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../automation/presentation/messaging_center/messaging_ambient_backdrop.dart';
import '../../application/browser_audio_playlist_controller.dart';
import '../../application/browser_downloads_notifier.dart';
import '../../application/browser_media_resolver.dart';
import '../../application/browser_music_history_store.dart';
import '../../application/browser_offline_music_cache.dart';
import '../../domain/browser_audio_track.dart';
import '../../infrastructure/browser_download_guard.dart';
import 'browser_audio_artwork_view.dart';
import 'browser_dialog_helper.dart';
import 'browser_downloads_header.dart';
import 'browser_downloads_loading_shimmer.dart';
import 'browser_downloads_music_groups.dart';
import 'browser_downloads_player_card.dart';
import 'browser_downloads_playlist_tile.dart';
part 'browser_download_tile.part.dart';
part 'browser_downloads_files_section.dart';
part 'browser_downloads_playlist_section.dart';

class BrowserDownloadsSheet extends ConsumerStatefulWidget {
  const BrowserDownloadsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context, useRootNavigator: true, isScrollControlled: true, backgroundColor: Colors.transparent,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const FractionallySizedBox(heightFactor: 0.92, child: BrowserDownloadsSheet()),
  );

  @override
  ConsumerState<BrowserDownloadsSheet> createState() => _BrowserDownloadsSheetState();
}

class _BrowserDownloadsSheetState extends ConsumerState<BrowserDownloadsSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<BrowserAudioTrack> _audioTracks = const [];
  BrowserAudioFilter _filter = BrowserAudioFilter.all;
  BrowserAudioSort _sort = BrowserAudioSort.recent;
  BrowserMusicCategoryView _categoryView = BrowserMusicCategoryView.songs;
  String? _selectedGroup;
  String _query = '';
  bool _showAllTab = false, _tabPicked = false, _loadingAudio = true;
  int _rebuildSeq = 0;

  @override
  void initState() {
    super.initState();
    BrowserMusicHistoryStore.entries.addListener(_refreshAudioTracks);
    BrowserOfflineMusicCache.cachedVideoIds.addListener(_refreshAudioTracks);
    unawaited(_initSources());
  }

  Future<void> _initSources() async {
    await Future.wait([BrowserMusicHistoryStore.ensureLoaded(), BrowserOfflineMusicCache.ensureIndexed()]);
    if (mounted) _refreshAudioTracks();
  }

  void _refreshAudioTracks() {
    if (!mounted) return;
    final seq = ++_rebuildSeq;
    final downloads = ref.read(browserDownloadsProvider);
    final cached = BrowserOfflineMusicCache.cachedVideoIds.value;
    final history = BrowserMusicHistoryStore.entries.value;
    unawaited(() async {
      final list = await buildUnifiedBrowserAudioTracks(downloads: downloads, cachedVideoIds: cached, historyEntries: history);
      if (!mounted || seq != _rebuildSeq) return;
      BrowserAudioPlaylistController.syncQueue(list);
      setState(() {
        _audioTracks = list;
        _loadingAudio = false;
        if (!_tabPicked && list.isEmpty && downloads.any((d) => !BrowserAudioTrack.isAudioDownload(d))) _showAllTab = true;
      });
    }());
  }

  Future<void> _importLocalAudio() async {
    final added = await pickLocalAudioFiles(ref.read(browserDownloadsProvider.notifier));
    if (added > 0 && mounted) {
      setState(() { _showAllTab = false; _tabPicked = true; });
      BrowserDialogHelper.showFeedback(context, '🎵 $added ${added == 1 ? "canción importada" : "canciones importadas"}');
    }
  }

  Future<void> _deleteTrack(BrowserAudioTrack track) async {
    await BrowserAudioPlaylistController.removeTrack(track.id);
    if (track.downloadRecord != null) {
      await ref.read(browserDownloadsProvider.notifier).removeEntry(track.downloadRecord!.id, deleteFile: true);
    } else if (track.videoId != null) {
      await BrowserOfflineMusicCache.removeTrack(track.videoId!);
    } else if (mounted) {
      BrowserDialogHelper.showFeedback(context, 'Este archivo vive en Music/NanoAI');
    }
  }

  @override
  void dispose() {
    BrowserMusicHistoryStore.entries.removeListener(_refreshAudioTracks);
    BrowserOfflineMusicCache.cachedVideoIds.removeListener(_refreshAudioTracks);
    _searchCtrl.dispose(); super.dispose();
  }

  void _playDownloadRecord(BrowserDownloadRecord rec) {
    final track = BrowserAudioTrack.fromDownload(rec);
    final idx = _audioTracks.indexWhere((t) => t.id == track.id);
    BrowserAudioPlaylistController.playQueue(idx >= 0 ? _audioTracks : [track, ..._audioTracks], idx >= 0 ? idx : 0);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<List<BrowserDownloadRecord>>(browserDownloadsProvider, (_, _) => _refreshAudioTracks());
    final items = ref.watch(browserDownloadsProvider);
    final q = _query.trim().toLowerCase();
    final filteredAudio = filterAndSortAudioTracks(tracks: _audioTracks, query: _query, filter: _filter, sort: _sort);
    // Excluye MP3 importados localmente de la pestaña Archivos (solo descargas reales).
    final realFiles = items.where((r) => !(r.sourceUrl.isEmpty && BrowserAudioTrack.isAudioDownload(r))).toList(growable: false);
    final filteredAll = q.isEmpty ? realFiles : realFiles.where((r) => '${r.filename} ${r.mimeType}'.toLowerCase().contains(q)).toList(growable: false);
    final offlineCount = _audioTracks.where((t) => t.isOfflineCache).length;
    final hasFinished = realFiles.any((i) => i.status != BrowserDownloadStatus.downloading);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nanoColors = NanoThemeExtension.of(context).colors;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: isDark ? nanoColors.background : const Color(0xFFF8FAFC)),
          MessagingAmbientBackdrop(isDark: isDark),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: Column(
                children: [
                  BrowserDownloadsHeader(
                    searchCtrl: _searchCtrl, query: _query, showAllTab: _showAllTab, hasFinished: hasFinished,
                    audioCount: _audioTracks.length, filesCount: realFiles.length,
                    onQueryChanged: (v) => setState(() => _query = v), onImportAudio: _importLocalAudio,
                    onClearFinished: () => ref.read(browserDownloadsProvider.notifier).clearFinished(),
                    onTabChanged: (tab) => setState(() { _showAllTab = tab; _tabPicked = true; }),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _showAllTab
                          ? _FilesSection(key: const ValueKey('dl_files'), records: filteredAll, query: q, onPlayAudio: _playDownloadRecord)
                          : _loadingAudio
                          ? const BrowserDownloadsLoadingShimmer(key: ValueKey('dl_loading'))
                          : _PlaylistSection(
                              key: const ValueKey('dl_music'), tracks: filteredAudio, allCount: _audioTracks.length,
                              offlineCount: offlineCount, query: q, filter: _filter, sort: _sort,
                              categoryView: _categoryView, selectedGroup: _selectedGroup,
                              onFilterChanged: (f) => setState(() { _filter = f; _selectedGroup = null; }),
                              onSortChanged: (so) => setState(() => _sort = so),
                              onCategoryViewChanged: (v) => setState(() { _categoryView = v; _selectedGroup = null; }),
                              onSelectGroup: (g) => setState(() => _selectedGroup = g), onDelete: _deleteTrack,
                            ),
                    ),
                  ),
                  const BrowserDownloadsPlayerCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
