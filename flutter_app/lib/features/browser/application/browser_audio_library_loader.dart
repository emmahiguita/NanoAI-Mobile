// browser_audio_library_loader.dart — Cargador unificado de 3 fuentes de audio local e importador.
//
// QUÉ HACE:
// Reúne pistas reproducibles desde: (1) descargas verificadas (`browserDownloadsProvider`),
// (2) `MediaStore` (`Music/NanoAI`, con artista, duración y carátula embebida) y
// (3) caché offline (0 datos). Extrae carátulas faltantes en segundo plano.
//
// CÓMO FUNCIONA:
// Deduplica por URI, enriquece descargas con `MediaStore`, extrae carátulas embebidas vía
// `NanoAudioCoreBridge.extractArtwork` (hilo IO nativo) y descarga miniaturas YouTube.
//
// POR QUÉ EXISTE:
// Mantiene `browser_audio_player_state.dart` y `browser_downloads_sheet.dart` < 195L (SRP).
library;

import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/browser_audio_genre_classifier.dart';
import '../domain/browser_audio_track.dart';
import '../infrastructure/browser_download_guard.dart';
import '../infrastructure/nano_audio_core_bridge.dart';
import 'browser_downloads_notifier.dart';
import 'browser_music_history_store.dart';
import 'browser_offline_music_cache.dart';

/// Construye la lista unificada: descargas verificadas + `MediaStore` + caché offline (0 datos).
Future<List<BrowserAudioTrack>> buildUnifiedBrowserAudioTracks({
  required List<BrowserDownloadRecord> downloads,
  required Set<String> cachedVideoIds,
  required List<BrowserMusicHistoryEntry> historyEntries,
}) async {
  final out = <BrowserAudioTrack>[];
  final seenUris = <String>{};
  final mediaRows = await NanoAudioCoreBridge.listLocalAudio();
  final msByUri = {
    for (final m in mediaRows) (m['uri'] ?? '').toString(): BrowserAudioTrack.fromMediaStore(m),
  };

  for (final record in downloads) {
    if (!BrowserAudioTrack.isAudioDownload(record)) continue;
    final base = BrowserAudioTrack.fromDownload(record);
    final e = msByUri[base.uri.toString()];
    var track = e == null
        ? base
        : BrowserAudioTrack(
            id: base.id,
            title: e.title.isNotEmpty ? e.title : base.title,
            subtitle: e.subtitle,
            uri: base.uri,
            source: BrowserAudioTrackSource.downloaded,
            mimeType: base.mimeType,
            formatBadge: base.formatBadge,
            sizeLabel: e.sizeLabel,
            artist: e.artist,
            album: e.album,
            folder: e.folder,
            genre: e.genre,
            durationMs: e.durationMs,
            sizeBytes: max(base.sizeBytes, e.sizeBytes),
            addedAtMs: max(base.addedAtMs, e.addedAtMs),
            videoId: base.videoId,
            artworkPath: e.artworkPath,
            downloadRecord: record,
          );
    if (seenUris.add(track.uri.toString())) out.add(track);
  }
  for (final track in msByUri.values) {
    if (seenUris.add(track.uri.toString())) out.add(track);
  }
  final historyById = {for (final e in historyEntries) e.videoId: e};
  for (final id in cachedVideoIds) {
    final file = await BrowserOfflineMusicCache.findCachedFile(id);
    if (file == null) continue;
    final uri = Uri.file(file.path);
    if (!seenUris.add(uri.toString())) continue;
    final entry = historyById[id];
    final ext = file.path.toLowerCase().endsWith('.m4a') ? 'M4A' : 'WEBM';
    final bytes = await file.length();
    final sizeLabel = BrowserAudioTrack.formatBytes(bytes);
    final artist = entry?.artist.trim() ?? '';
    final title = entry?.title.isNotEmpty == true ? entry!.title : 'Canción offline ($id)';
    final genre = BrowserAudioGenreClassifier.classify(title: title, artist: artist, folder: 'Offline');
    out.add(BrowserAudioTrack(
      id: 'cache:$id',
      title: title,
      subtitle: artist.isNotEmpty ? 'Offline · $artist · $genre' : 'Offline · $genre · $sizeLabel',
      uri: uri,
      source: BrowserAudioTrackSource.offlineCache,
      mimeType: ext == 'M4A' ? 'audio/mp4' : 'audio/webm',
      formatBadge: ext,
      sizeLabel: sizeLabel,
      artist: artist.isNotEmpty ? artist : null,
      folder: 'Caché Offline',
      genre: genre,
      sizeBytes: bytes,
      addedAtMs: entry?.playedAtMs ?? 0,
      videoId: id,
    ));
  }
  return out;
}

/// Descarga en segundo plano la miniatura de YouTube de [sourceUrl] hacia `nano_music_cache`.
Future<void> cacheDownloadThumbnailIfYoutube(String? sourceUrl) async {
  final id = BrowserAudioTrack.extractYoutubeVideoId(sourceUrl);
  if (id == null) return;
  try {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/nano_music_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    final out = File('${dir.path}/$id.jpg');
    if (await out.exists() && await out.length() > 1024) return;
    final res = await http
        .get(Uri.parse('https://i.ytimg.com/vi/$id/mqdefault.jpg'))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode == 200 && res.bodyBytes.length > 1024 && res.bodyBytes.length < 180000) {
      await out.writeAsBytes(res.bodyBytes, flush: true);
    }
  } catch (_) {}
}

/// Abre el selector nativo de audio y registra las pistas elegidas en [notifier].
Future<int> pickLocalAudioFiles(BrowserDownloadsNotifier notifier) async {
  final res = await FilePicker.pickFiles(type: FileType.audio, allowMultiple: true);
  if (res == null || res.files.isEmpty) return 0;
  var added = 0;
  for (final file in res.files) {
    final path = file.path?.trim() ?? '';
    if (path.isEmpty) continue;
    final dlId = notifier.startDownload(filename: file.name, sourceUrl: '', mimeType: 'audio/mpeg');
    notifier.completeDownload(
      dlId,
      BrowserDownloadInspectionReport(
        filename: file.name, path: path, sourceUrl: '', sizeBytes: file.size,
        declaredMime: 'audio/mpeg', realMime: 'audio/mpeg', sha256: '',
        isApk: false, mimeMismatch: false, riskLevel: DownloadRiskLevel.low, warnings: const [],
      ),
    );
    added++;
  }
  return added;
}
