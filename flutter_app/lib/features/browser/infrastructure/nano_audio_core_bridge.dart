// nano_audio_core_bridge.dart — Puente Flutter hacia Nano Audio Core nativo (Media3 / ExoPlayer).
//
// QUÉ HACE:
// Controla reproducción de audio puro (24–96 kbps), caché streaming LRU y descargas offline
// persistentes Wi-Fi-only para fuentes autorizadas (archivos locales, beats propios y URLs directas).
//
// CÓMO FUNCIONA:
// Se comunica con `NanoAudioCoreChannel.kt` vía `MethodChannel('dev.nanoai.mobile/audio_core')`
// y `EventChannel('dev.nanoai.mobile/audio_core_events')`, rechazando dominios de YouTube en cliente.
//
// POR QUÉ EXISTE:
// Separa estrictamente la navegación YouTube WebView del núcleo nativo offline (< 199 líneas).
library;

import 'package:flutter/services.dart';

/// Perfil adaptativo de techo de bitrate para Nano Audio Core (Media3).
enum NanoAudioDataMode {
  ultraSaver('ultra_saver', 24000, 'Ultra Ahorro (24 kbps · ~10.8 MB/h)'),
  saver('saver', 48000, 'Ahorro (48 kbps · ~21.6 MB/h)'),
  balanced('balanced', 64000, 'Equilibrado (64 kbps · ~28.8 MB/h)'),
  high('high', 96000, 'Alta (96 kbps · ~43.2 MB/h)');

  const NanoAudioDataMode(this.wireValue, this.maxBitrateBps, this.label);
  final String wireValue;
  final int maxBitrateBps;
  final String label;
}

/// Estado resumido de una descarga offline registrada en `DownloadIndex` de Media3.
class NanoAudioDownloadEntry {
  const NanoAudioDownloadEntry({
    required this.id,
    required this.url,
    required this.state,
    required this.percent,
    required this.bytesDownloaded,
  });

  final String id;
  final String url;
  final String state;
  final double percent;
  final int bytesDownloaded;

  bool get isCompleted => state == 'completed';

  factory NanoAudioDownloadEntry.fromMap(Map<dynamic, dynamic> map) =>
      NanoAudioDownloadEntry(
        id: map['id']?.toString() ?? '',
        url: map['url']?.toString() ?? '',
        state: map['state']?.toString() ?? 'other',
        percent: (map['percent'] as num?)?.toDouble() ?? 0,
        bytesDownloaded: (map['bytesDownloaded'] as num?)?.toInt() ?? 0,
      );
}

/// Cliente tipado del motor nativo Media3 para fuentes directas y locales autorizadas.
abstract final class NanoAudioCoreBridge {
  static const MethodChannel _channel = MethodChannel('dev.nanoai.mobile/audio_core');
  static const EventChannel _events = EventChannel('dev.nanoai.mobile/audio_core_events');

  /// Valida que [uri] sea un archivo local o URL directa autorizada (nunca YouTube).
  static bool isAuthorizedSource(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'file' || scheme == 'content') return true;
    if (scheme != 'https' && scheme != 'http') return false;
    final host = uri.host.toLowerCase();
    const forbidden = {'youtube.com', 'youtu.be', 'googlevideo.com', 'youtube-nocookie.com'};
    return host.isNotEmpty &&
        !forbidden.any((d) => host == d || host.endsWith('.$d'));
  }

  /// Flujo reactivo del estado del reproductor nativo Media3.
  static Stream<Map<String, dynamic>> stateStream() => _events
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => Map<String, dynamic>.from(e as Map));

  /// Reproduce una fuente directa o local autorizada con techo de bitrate [mode].
  static Future<Map<String, dynamic>> playAuthorized(
    Uri uri, {
    NanoAudioDataMode mode = NanoAudioDataMode.balanced,
  }) async {
    if (!isAuthorizedSource(uri)) {
      throw ArgumentError('Fuente no autorizada para Nano Audio Core: ${uri.host}');
    }
    final res = await _channel.invokeMapMethod<String, dynamic>('play', {
      'url': uri.toString(),
      'maxBitrateBps': mode.maxBitrateBps,
    });
    return res ?? const <String, dynamic>{};
  }

  static Future<void> pause() => _channel.invokeMethod<void>('pause');
  static Future<void> resume() => _channel.invokeMethod<void>('resume');
  static Future<void> stop() => _channel.invokeMethod<void>('stop');

  static Future<void> seek(Duration position) =>
      _channel.invokeMethod<void>('seek', {'positionMs': position.inMilliseconds});

  /// Ajusta la velocidad de reproducción (`0.5x`–`2.5x`) en el motor nativo Media3.
  static Future<void> setSpeed(double speed) =>
      _channel.invokeMethod<void>('setSpeed', {'speed': speed.clamp(0.5, 2.5)});

  /// Lista los archivos de audio guardados en `Music/NanoAI` desde `MediaStore`.
  static Future<List<Map<String, dynamic>>> listLocalAudio() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listLocalAudio') ?? const [];
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Extrae y cachea la carátula embebida de un archivo local (`file://` o `content://`).
  static Future<String?> extractArtwork(String uri) async {
    if (uri.trim().isEmpty) return null;
    try {
      return await _channel.invokeMethod<String>('extractArtwork', {'uri': uri.trim()});
    } catch (_) {
      return null;
    }
  }

  /// Cambia en caliente el techo de bitrate adaptativo (`24`–`96` kbps).
  static Future<void> setDataMode(NanoAudioDataMode mode) =>
      _channel.invokeMethod<void>('setDataMode', {'mode': mode.wireValue});

  /// Encola una descarga offline persistente en `DownloadManager` (con resume y Wi-Fi-only).
  static Future<bool> downloadAuthorized({
    required String id,
    required Uri uri,
  }) async {
    if (id.trim().isEmpty || !isAuthorizedSource(uri)) return false;
    return await _channel.invokeMethod<bool>('download', {
          'id': id.trim(),
          'url': uri.toString(),
        }) ??
        false;
  }

  static Future<void> removeDownload(String id) =>
      _channel.invokeMethod<void>('removeDownload', {'id': id.trim()});

  static Future<void> setWifiOnly(bool wifiOnly) =>
      _channel.invokeMethod<void>('setWifiOnly', {'wifiOnly': wifiOnly});

  /// Lista las descargas persistentes registradas en el `DownloadIndex` nativo.
  static Future<List<NanoAudioDownloadEntry>> listDownloads() async {
    final raw = await _channel.invokeListMethod<dynamic>('listDownloads') ?? const [];
    return raw
        .whereType<Map>()
        .map(NanoAudioDownloadEntry.fromMap)
        .toList(growable: false);
  }
}
