part of 'browser_offline_music_cache.dart';

// browser_offline_music_downloader.part.dart — Descarga en streaming y expulsión LRU de audio offline.
//
// QUÉ HACE:
// Descarga pistas Solo-Audio (`webm`/`m4a`, <= 12 MB) hacia archivos temporales `.part`,
// las renombra atómicamente al completar y mantiene el directorio por debajo de 60 MB (LRU).
//
// CÓMO FUNCIONA:
// Usa [http.Client] en streaming para evitar buffers grandes en RAM y borra las pistas más
// antiguas por fecha de modificación (`lastModified`) al superar el tope de almacenamiento.
//
// POR QUÉ EXISTE:
// Separa la E/S de red y gestión LRU del estado reactivo y control Media3 (< 120 líneas, SRP).

/// Valida que la URL provenga únicamente de `https://*.googlevideo.com` (anti-SSRF).
Uri? _parseAllowedGoogleVideoUri(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  final host = uri?.host.toLowerCase() ?? '';
  if (uri == null || uri.scheme != 'https') return null;
  return (host == 'googlevideo.com' || host.endsWith('.googlevideo.com')) ? uri : null;
}

Future<void> _downloadTrackToCache(String id, String url, String ext) async {
  final client = http.Client();
  File? partFile;
  try {
    if (await BrowserOfflineMusicCache.findCachedFile(id) != null) {
      BrowserOfflineMusicCache.cachedVideoIds.value = {
        ...BrowserOfflineMusicCache.cachedVideoIds.value,
        id,
      };
      return;
    }
    final dir = await BrowserOfflineMusicCache._resolveDir();
    final target = File('${dir.path}/$id.$ext');
    partFile = File('${target.path}.part');
    final req = http.Request('GET', Uri.parse(url))
      ..headers['User-Agent'] = Platform.isIOS
          ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Mobile/15E148 Safari/604.1'
          : 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36';
    final resp = await client.send(req).timeout(const Duration(seconds: 20));
    if (resp.statusCode < 200 || resp.statusCode >= 300) return;
    final sink = partFile.openWrite();
    var total = 0;
    try {
      await for (final chunk in resp.stream.timeout(const Duration(seconds: 25))) {
        total += chunk.length;
        if (total > BrowserOfflineMusicCache._maxTrackBytes) {
          await sink.close();
          await _safeDeleteFile(partFile);
          return;
        }
        sink.add(chunk);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (total < BrowserOfflineMusicCache._minTrackBytes) {
      await _safeDeleteFile(partFile);
      return;
    }
    await partFile.rename(target.path);
    unawaited(_cacheThumbnail(dir, id));
    BrowserOfflineMusicCache.cachedVideoIds.value = {
      ...BrowserOfflineMusicCache.cachedVideoIds.value,
      id,
    };
    await _evictCacheLruIfNeeded(dir);
  } catch (_) {
    await _safeDeleteFile(partFile);
  } finally {
    client.close();
    BrowserOfflineMusicCache._inFlight.remove(id);
  }
}

Future<void> _cacheThumbnail(Directory dir, String id) async {
  try {
    final thumb = File('${dir.path}/$id.jpg');
    if (await thumb.exists() && await thumb.length() > 1024) return;
    final res = await http
        .get(Uri.parse('https://i.ytimg.com/vi/$id/mqdefault.jpg'))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode == 200 && res.bodyBytes.length > 1024 && res.bodyBytes.length < 150000) {
      await thumb.writeAsBytes(res.bodyBytes, flush: true);
    }
  } catch (_) {}
}

Future<void> _deleteSingleTrackFiles(Directory dir, String id) async {
  for (final ext in const ['webm', 'm4a', 'jpg']) {
    await _safeDeleteFile(File('${dir.path}/$id.$ext'));
  }
}

Future<bool> _playRelativeOfflineTrack(int delta) async {
  final cached = BrowserOfflineMusicCache.cachedVideoIds.value;
  final queue = BrowserMusicHistoryStore.entries.value
      .where((e) => cached.contains(e.videoId))
      .toList(growable: false);
  if (queue.isEmpty) return false;
  final currentId = BrowserOfflineMusicCache.offlineNowPlaying.value?.videoId;
  final idx = currentId == null ? -1 : queue.indexWhere((e) => e.videoId == currentId);
  final nextIdx = idx < 0 ? 0 : (idx + delta + queue.length) % queue.length;
  return BrowserOfflineMusicCache.playOffline(queue[nextIdx]);
}

Future<void> _safeDeleteFile(File? f) async {
  if (f == null) return;
  try {
    if (await f.exists()) await f.delete();
  } catch (_) {}
}

Future<void> _indexCachedDir(Directory dir) async {
  final ids = <String>{};
  await for (final entity in dir.list(followLinks: false)) {
    if (entity is! File) continue;
    final name = entity.uri.pathSegments.last;
    if (name.endsWith('.part') || name.endsWith('.jpg')) continue;
    final id = BrowserOfflineMusicCache._idFromFilename(name);
    if (BrowserOfflineMusicCache._validIdRe.hasMatch(id) &&
        await entity.length() >= BrowserOfflineMusicCache._minTrackBytes) {
      ids.add(id);
    }
  }
  BrowserOfflineMusicCache.cachedVideoIds.value = ids;
}

Future<void> _clearAllCachedFiles(Directory dir) async {
  if (!await dir.exists()) return;
  await for (final e in dir.list(followLinks: false)) {
    if (e is File) await _safeDeleteFile(e);
  }
}

Future<void> _evictCacheLruIfNeeded(Directory dir) async {
  final entries = <({File file, int bytes, DateTime modified})>[];
  var total = 0;
  await for (final e in dir.list(followLinks: false)) {
    if (e is! File || e.path.endsWith('.part')) continue;
    final stat = await e.stat();
    total += stat.size;
    entries.add((file: e, bytes: stat.size, modified: stat.modified));
  }
  if (total <= BrowserOfflineMusicCache._maxCacheBytes) return;
  entries.sort((a, b) => a.modified.compareTo(b.modified));
  final removedIds = <String>{};
  for (final item in entries) {
    if (total <= BrowserOfflineMusicCache._maxCacheBytes) break;
    await _safeDeleteFile(item.file);
    total -= item.bytes;
    final name = item.file.uri.pathSegments.last;
    if (!name.endsWith('.jpg')) {
      removedIds.add(BrowserOfflineMusicCache._idFromFilename(name));
    }
  }
  if (removedIds.isNotEmpty) {
    BrowserOfflineMusicCache.cachedVideoIds.value =
        BrowserOfflineMusicCache.cachedVideoIds.value.difference(removedIds);
  }
}
