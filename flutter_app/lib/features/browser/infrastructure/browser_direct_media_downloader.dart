// browser_direct_media_downloader.dart — Descargador HTTP Range de audio/vídeo para iOS.
//
// QUÉ HACE:
// Descarga flujos directos de audio (`M4A`/`MP3`/`AAC`/`WAV`/`WebM`/`OGG`/`FLAC`) y vídeo (`MP4`)
// por bloques `Range` de 1 MiB hacia `Documents/NanoAI/Music` (o `Videos`) en iOS, haciéndolos
// visibles en la app **Archivos** y reproducibles al instante en **Descargas → Música**.
//
// CÓMO FUNCIONA:
// Escribe primero en un archivo temporal `.part` con `Accept-Encoding: identity`, renombra
// atómicamente al completar y libera `HttpClient`/`IOSink` determinísticamente en `finally`.
//
// POR QUÉ EXISTE:
// `dev.nanoai/floating` (`NanoMusicRangeDownloader.kt`) es exclusivo de Android; iOS necesita
// un descargador real equivalente sin errores `MissingPluginException` (< 170 líneas, SRP).
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

typedef DirectMediaDownloadResult = ({
  bool ok,
  String? path,
  String? contentUri,
  int sizeBytes,
  String? error,
});

/// Descargador multi-bloque HTTP Range multiplataforma (usado en iOS por [BrowserMediaResolver]).
abstract final class BrowserDirectMediaDownloader {
  const BrowserDirectMediaDownloader._();

  static const int _chunkSize = 1024 * 1024;
  static const int _maxBytes = 250 * 1024 * 1024;
  static const Set<String> _validExts = {
    'm4a', 'mp3', 'webm', 'ogg', 'opus', 'wav', 'aac', 'flac', 'mp4',
  };

  /// Descarga [url] en bloques `Range` de 1 MiB y devuelve ruta final y tamaño real.
  static Future<DirectMediaDownloadResult> download({
    required String url,
    required String filename,
    required String mimeType,
    required bool isAudio,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return (ok: false, path: null, contentUri: null, sizeBytes: 0, error: 'URL inválida');
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 15);
    File? partFile;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final sub = isAudio ? 'NanoAI/Music' : 'NanoAI/Videos';
      final dir = Directory('${docs.path}/$sub');
      if (!await dir.exists()) await dir.create(recursive: true);

      final cleanMime = mimeType.split(';').first.trim().isEmpty
          ? (isAudio ? 'audio/mp4' : 'video/mp4')
          : mimeType.split(';').first.trim();
      final safeName = _uniqueName(dir, _sanitizeFilename(filename, cleanMime, isAudio));
      final target = File('${dir.path}/$safeName');
      partFile = File('${target.path}.part');
      final isGoogleVideo = uri.host.toLowerCase().contains('googlevideo.com');

      final written = await _streamRangeChunks(
        client: client,
        uri: uri,
        partFile: partFile,
        isGoogleVideo: isGoogleVideo,
      );
      if (written <= 0) {
        await _safeDelete(partFile);
        return (ok: false, path: null, contentUri: null, sizeBytes: 0, error: 'No se pudo descargar el flujo de audio/vídeo');
      }
      await partFile.rename(target.path);
      return (ok: true, path: target.path, contentUri: Uri.file(target.path).toString(), sizeBytes: written, error: null);
    } catch (e) {
      await _safeDelete(partFile);
      return (ok: false, path: null, contentUri: null, sizeBytes: 0, error: e.toString());
    } finally {
      client.close(force: true);
    }
  }

  static Future<int> _streamRangeChunks({
    required HttpClient client,
    required Uri uri,
    required File partFile,
    required bool isGoogleVideo,
  }) async {
    final sink = partFile.openWrite();
    var offset = 0, totalLength = -1;
    try {
      while (totalLength < 0 || offset < totalLength) {
        if (offset >= _maxBytes) return -1;
        final upper = totalLength > 0 ? totalLength - 1 : offset + _chunkSize - 1;
        final end = (offset + _chunkSize - 1) < upper ? (offset + _chunkSize - 1) : upper;
        final req = await client.getUrl(uri).timeout(const Duration(seconds: 15));
        req.followRedirects = true;
        req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-$end');
        if (!isGoogleVideo) {
          req.headers.set(
            HttpHeaders.userAgentHeader,
            'Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X) '
            'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Mobile/15E148 Safari/604.1',
          );
        }
        final res = await req.close().timeout(const Duration(seconds: 20));
        if (res.statusCode != HttpStatus.partialContent && res.statusCode != HttpStatus.ok) {
          return -1;
        }
        if (totalLength < 0) {
          totalLength = _parseTotalLength(
            res.headers.value(HttpHeaders.contentRangeHeader),
            res.contentLength,
          );
        }
        var chunkRead = 0;
        await for (final bytes in res.timeout(const Duration(seconds: 25))) {
          if (bytes.isEmpty) continue;
          if (offset + chunkRead + bytes.length > _maxBytes) return -1;
          sink.add(bytes);
          chunkRead += bytes.length;
        }
        if (chunkRead <= 0) break;
        offset += chunkRead;
        if (res.statusCode == HttpStatus.ok || (totalLength < 0 && chunkRead < _chunkSize)) {
          break;
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return (offset > 0 && (totalLength < 0 || offset >= totalLength)) ? offset : -1;
  }

  static int _parseTotalLength(String? contentRange, int contentLength) {
    if (contentRange != null && contentRange.isNotEmpty) {
      final slash = contentRange.lastIndexOf('/');
      if (slash >= 0) {
        final parsed = int.tryParse(contentRange.substring(slash + 1).trim());
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return contentLength > 0 ? contentLength : -1;
  }

  static String _sanitizeFilename(String raw, String mime, bool isAudio) {
    final clean = raw.replaceAll(RegExp(r'[^\w.\- ]+', unicode: true), '').trim();
    final dot = clean.lastIndexOf('.');
    final ext = (dot > 0 && dot < clean.length - 1)
        ? clean.substring(dot + 1).toLowerCase()
        : '';
    final targetExt = _validExts.contains(ext)
        ? ext
        : (mime.contains('mpeg') ? 'mp3' : (mime.contains('webm') ? 'webm' : (isAudio ? 'm4a' : 'mp4')));
    final stemRaw = (dot > 0 ? clean.substring(0, dot) : clean).replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
    final stem = stemRaw.isEmpty
        ? (isAudio ? 'nano_musica' : 'nano_video')
        : (stemRaw.length > 56 ? stemRaw.substring(0, 56) : stemRaw);
    return '$stem.$targetExt';
  }

  static String _uniqueName(Directory dir, String name) {
    if (!File('${dir.path}/$name').existsSync()) return name;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    for (var i = 1; i < 1000; i++) {
      final candidate = '${stem}_$i$ext';
      if (!File('${dir.path}/$candidate').existsSync()) return candidate;
    }
    return '${stem}_${DateTime.now().millisecondsSinceEpoch}$ext';
  }

  static Future<void> _safeDelete(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
