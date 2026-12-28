// browser_offline_music_cache.dart — Caché musical LRU acotado (<= 60 MB) y reproducción local Media3.
//
// QUÉ HACE:
// Almacena automáticamente los streams Solo-Audio (Opus/AAC, ~1.3 MB por pista) resueltos por
// [BrowserYtAudioOnlyEngine] en un directorio temporal acotado y reproduce pistas cacheadas
// 100% sin datos ni Wi-Fi usando [NanoAudioCoreBridge] (Media3/ExoPlayer nativo `file://`).
//
// CÓMO FUNCIONA:
// Delega la descarga en streaming y expulsión LRU a `browser_offline_music_downloader.part.dart`,
// expone [cachedVideoIds] y [offlineNowPlaying] como [ValueNotifier] y ofrece control Media3.
//
// POR QUÉ EXISTE:
// Permite escuchar el historial musical en Modo Avión con 0 bytes de red y 0 KB extra en el APK (< 165L).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../infrastructure/nano_audio_core_bridge.dart';
import 'browser_audio_playlist_controller.dart';
import 'browser_music_history_store.dart';

part 'browser_offline_music_downloader.part.dart';

/// Estado reactivo de la pista reproducida desde el caché local offline.
typedef OfflineTrackState = ({String videoId, String title, bool playing});

/// Gestor de caché LRU offline y puente de reproducción local Media3.
abstract final class BrowserOfflineMusicCache {
  static const int _maxCacheBytes = 60 * 1024 * 1024;
  static const int _maxTrackBytes = 12 * 1024 * 1024;
  static const int _minTrackBytes = 24 * 1024;
  static const String _dirName = 'nano_music_cache';
  static const String jsHandlerName = 'nanoMusicAudioResolved';
  static final RegExp _validIdRe = RegExp(r'^[A-Za-z0-9_-]{8,16}$');

  static final ValueNotifier<Set<String>> cachedVideoIds = ValueNotifier<Set<String>>(const {});
  static final ValueNotifier<OfflineTrackState?> offlineNowPlaying =
      ValueNotifier<OfflineTrackState?>(null);

  static final Set<String> _inFlight = <String>{};
  static StreamSubscription<Map<String, dynamic>>? _playerSub;
  static bool _indexed = false;
  static Directory? _cacheDir;

  /// Registra el handler JS `nanoMusicAudioResolved` en [controller] para auto-cachear Solo-Audio.
  static void attachWebViewHandler(
    InAppWebViewController controller, {
    required bool Function() isCurrent,
  }) {
    controller.addJavaScriptHandler(
      handlerName: jsHandlerName,
      callback: (args) {
        if (isCurrent() && args.isNotEmpty && args.first is Map) {
          final m = args.first as Map;
          cacheStreamIfNeeded(
            videoId: (m['videoId'] ?? '').toString(),
            streamUrl: (m['url'] ?? '').toString(),
            ext: (m['ext'] ?? 'webm').toString(),
          );
        }
        return null;
      },
    );
  }

  /// Indexa una sola vez los archivos ya guardados en disco para reflejar su estado en la UI.
  static Future<void> ensureIndexed() async {
    if (_indexed) return;
    _indexed = true;
    try {
      await _indexCachedDir(await _resolveDir());
    } catch (_) {}
  }

  static String _idFromFilename(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  /// Devuelve el archivo local cacheado para [videoId] si existe y es válido.
  static Future<File?> findCachedFile(String videoId) async {
    if (!_validIdRe.hasMatch(videoId)) return null;
    final dir = await _resolveDir();
    for (final ext in const ['webm', 'm4a']) {
      final file = File('${dir.path}/$videoId.$ext');
      if (await file.exists() && await file.length() >= _minTrackBytes) return file;
    }
    return null;
  }

  /// Guarda en segundo plano el stream Solo-Audio resuelto si aún no existe en disco.
  static void cacheStreamIfNeeded({required String videoId, required String streamUrl, String ext = 'webm'}) {
    final id = videoId.trim();
    final uri = _parseAllowedGoogleVideoUri(streamUrl);
    if (!_validIdRe.hasMatch(id) || uri == null) return;
    if (cachedVideoIds.value.contains(id) || !_inFlight.add(id)) return;
    unawaited(_downloadTrackToCache(id, uri.toString(), ext == 'm4a' ? 'm4a' : 'webm'));
  }

  /// Reproduce [entry] 100% offline usando Media3 nativo (`file://`). Devuelve `false` si no está cacheada.
  static Future<bool> playOffline(BrowserMusicHistoryEntry entry) async {
    final file = await findCachedFile(entry.videoId);
    if (file == null) return false;
    _ensurePlayerListener();
    try {
      await file.setLastModified(DateTime.now());
      await NanoAudioCoreBridge.playAuthorized(
        Uri.file(file.path),
        mode: NanoAudioDataMode.ultraSaver,
      );
      offlineNowPlaying.value = (videoId: entry.videoId, title: entry.title, playing: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Devuelve la miniatura local en caché si existe (para ver portadas en Modo Avión).
  static File? cachedThumbFileSync(String videoId) {
    final dir = _cacheDir;
    if (dir == null || !_validIdRe.hasMatch(videoId)) return null;
    final f = File('${dir.path}/$videoId.jpg');
    return f.existsSync() ? f : null;
  }

  /// Reproduce la siguiente o anterior canción disponible en caché offline.
  static Future<bool> playNextOffline() => _playRelativeOfflineTrack(1);
  static Future<bool> playPreviousOffline() => _playRelativeOfflineTrack(-1);

  /// Elimina una canción individual del caché en disco (audio + miniatura).
  static Future<void> removeTrack(String videoId) async {
    if (offlineNowPlaying.value?.videoId == videoId) await stopOffline();
    cachedVideoIds.value = {...cachedVideoIds.value}..remove(videoId);
    try {
      await _deleteSingleTrackFiles(await _resolveDir(), videoId);
    } catch (_) {}
  }

  static void _ensurePlayerListener() {
    if (_playerSub != null) return;
    _playerSub = NanoAudioCoreBridge.stateStream().listen((event) {
      if (offlineNowPlaying.value == null || BrowserAudioPlaylistController.hasActiveTrack) return;
      if (event['state']?.toString() == 'ended' || (event['playbackState'] as num?)?.toInt() == 4) {
        unawaited(playNextOffline());
      }
    }, onError: (_) {});
  }

  /// Pausa o reanuda la pista offline activa en Media3.
  static Future<void> togglePause() async {
    final cur = offlineNowPlaying.value;
    if (cur == null) return;
    try {
      if (cur.playing) {
        await NanoAudioCoreBridge.pause();
        offlineNowPlaying.value = (videoId: cur.videoId, title: cur.title, playing: false);
      } else {
        await NanoAudioCoreBridge.resume();
        offlineNowPlaying.value = (videoId: cur.videoId, title: cur.title, playing: true);
      }
    } catch (_) {}
  }

  /// Detiene el reproductor offline local y libera la suscripción de eventos Media3.
  static Future<void> stopOffline() async {
    offlineNowPlaying.value = null;
    final sub = _playerSub;
    _playerSub = null;
    try { await sub?.cancel(); await NanoAudioCoreBridge.stop(); } catch (_) {}
  }

  /// Elimina todas las pistas del caché offline para liberar espacio al instante.
  static Future<void> clearCache() async {
    await stopOffline();
    cachedVideoIds.value = const {};
    try {
      await _clearAllCachedFiles(await _resolveDir());
    } catch (_) {}
  }

  static Future<Directory> _resolveDir() async {
    if (_cacheDir != null && await _cacheDir!.exists()) return _cacheDir!;
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/$_dirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    _cacheDir = dir;
    return dir;
  }
}
