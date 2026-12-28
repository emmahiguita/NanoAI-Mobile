// browser_youtube_music_history_view.dart — Historial musical YouTube 100% offline, reordenable y eliminable.
//
// QUÉ HACE:
// Muestra las canciones escuchadas recientemente en YouTube con miniaturas offline/online,
// permite quitar cualquier canción individual (deslizar o botón `×`), reordenar la cola
// arrastrando arriba/abajo y reproducir pistas cacheadas sin internet ni datos (0 bytes).
//
// CÓMO FUNCIONA:
// Hidrata [BrowserMusicHistoryStore] y [BrowserOfflineMusicCache], renderiza la mini-barra
// [BrowserOfflineMusicBar] encima de un [ReorderableListView.builder] con [BrowserMusicHistoryTile].
//
// POR QUÉ EXISTE:
// Da una experiencia musical offline completa, fluida y sin peso extra en el APK (< 145 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_history_notifier.dart';
import '../../application/browser_music_history_store.dart';
import '../../application/browser_offline_music_cache.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import 'browser_music_history_tile.dart';
import 'browser_offline_music_bar.dart';

/// Vista de pestaña "Música" dentro del panel de Historial y Marcadores.
class BrowserYouTubeMusicHistoryView extends ConsumerWidget {
  const BrowserYouTubeMusicHistoryView({
    super.key,
    required this.history,
    required this.onSelectUrl,
  });

  final List<BrowserHistoryItem> history;
  final ValueChanged<String> onSelectUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    BrowserMusicHistoryStore.ensureLoaded();
    BrowserOfflineMusicCache.ensureIndexed();
    return ValueListenableBuilder<Set<String>>(
      valueListenable: BrowserOfflineMusicCache.cachedVideoIds,
      builder: (context, cachedIds, _) => ValueListenableBuilder<List<BrowserMusicHistoryEntry>>(
        valueListenable: BrowserMusicHistoryStore.entries,
        builder: (context, liveEntries, _) {
          final tracks = _mergeTracks(liveEntries, history);
          if (tracks.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.music_note_rounded, size: 36, color: Colors.grey.withValues(alpha: 0.5)),
                    const SizedBox(height: 6),
                    const Text(
                      'Reproduce una canción en YouTube y aparecerá aquí al instante',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final cs = Theme.of(context).colorScheme;
          return Column(
            children: [
              const BrowserOfflineMusicBar(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      cachedIds.isEmpty
                          ? 'Solo-Audio (~22 MB/h) · Auto-caché offline'
                          : '${cachedIds.length} offline (0 datos) · arrastra para ordenar',
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      BrowserMusicHistoryStore.clear();
                      BrowserOfflineMusicCache.clearCache();
                    },
                    icon: const Icon(Icons.delete_sweep_rounded, size: 14),
                    label: const Text('Limpiar', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: ReorderableListView.builder(
                  physics: const BouncingScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: tracks.length,
                  onReorderItem: (oldIdx, newIdx) {
                    HapticFeedback.selectionClick();
                    BrowserMusicHistoryStore.reorder(oldIdx, newIdx);
                  },
                  itemBuilder: (context, index) {
                    final track = tracks[index];
                    final isOffline = cachedIds.contains(track.videoId);
                    return BrowserMusicHistoryTile(
                      key: ValueKey('track_${track.videoId}'),
                      index: index,
                      track: track,
                      isOffline: isOffline,
                      onRemove: () {
                        BrowserMusicHistoryStore.removeByVideoId(track.videoId);
                        BrowserOfflineMusicCache.removeTrack(track.videoId);
                      },
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final musicMode =
                            ref.read(browserPrivacyShieldProvider).audioOnlyMusicEnabled;
                        // Solo reproduce audio offline cuando Modo música está activo; si se desactivó, abre el vídeo.
                        if (musicMode &&
                            isOffline &&
                            await BrowserOfflineMusicCache.playOffline(track)) {
                          return;
                        }
                        onSelectUrl(track.url);
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static List<BrowserMusicHistoryEntry> _mergeTracks(
    List<BrowserMusicHistoryEntry> live,
    List<BrowserHistoryItem> webHistory,
  ) {
    final seen = <String>{};
    final out = <BrowserMusicHistoryEntry>[];
    for (final e in live) {
      if (seen.add(e.videoId)) out.add(e);
    }
    for (final item in webHistory) {
      final id = _videoIdFromUrl(item.url);
      if (id == null || !seen.add(id)) continue;
      final clean = item.title
          .replaceAll(RegExp(r'\s*-\s*YouTube(\s+Music)?$', caseSensitive: false), '')
          .trim();
      out.add(BrowserMusicHistoryEntry(
        videoId: id,
        title: clean.isNotEmpty ? clean : 'Canción ($id)',
        artist: '',
        url: 'https://m.youtube.com/watch?v=$id',
        playedAtMs: item.visitedAt.millisecondsSinceEpoch,
      ));
    }
    return out;
  }

  static String? _videoIdFromUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final id = uri.pathSegments.first;
      return id.length >= 8 ? id : null;
    }
    if (!host.contains('youtube.com')) return null;
    final v = uri.queryParameters['v'];
    return (v != null && v.length >= 8) ? v : null;
  }
}
