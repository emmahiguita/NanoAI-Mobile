import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Gestión persistente, apertura segura y miniaturas de multimedia de Nano Tienda.
///
/// QUÉ HACE:
/// 1. Copia imágenes, videos y archivos adjuntos desde rutas temporales (`/cache/file_picker/`)
///    hacia almacenamiento persistente propio (`nano_store_media/<productId>/`).
/// 2. Abre videos/archivos en Android mediante `FileProvider` (`content://`) sin `FileUriExposedException`.
/// 3. Genera y cachea fotogramas reales de video vía `MediaMetadataRetriever` nativo.
/// 4. Permite capturar fotografías directamente con la cámara del sistema.
///
/// POR QUÉ EXISTE:
/// Evita que Android borre las fotos y videos de la tienda al limpiar caché (< 145 líneas).
abstract final class StoreMediaStorage {
  static const _channel = MethodChannel('com.nanoai/media_capture');
  static const _maxThumbCache = 80;
  static final Map<String, String> _thumbCache = <String, String>{};
  static final Map<String, Future<String?>> _thumbPending = <String, Future<String?>>{};

  /// Copia un archivo elegido al directorio persistente del producto si aún está en caché.
  static Future<String?> persistFile(String? rawPath, String productId) async {
    final clean = rawPath?.trim() ?? '';
    if (clean.isEmpty) return null;
    if (clean.startsWith('assets/') || clean.startsWith('http')) return clean;

    try {
      final normalized =
          clean.startsWith('file://') ? Uri.parse(clean).toFilePath() : clean;
      final source = File(normalized);
      if (!await source.exists()) return clean;
      if (normalized.contains('nano_store_media')) return normalized;

      final support = await getApplicationSupportDirectory();
      final safeId = productId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final dir = Directory('${support.path}/nano_store_media/$safeId');
      if (!await dir.exists()) await dir.create(recursive: true);

      final baseName = normalized.split(RegExp(r'[/\\]')).last;
      final safeName = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      var target = File('${dir.path}/$safeName');
      if (await target.exists()) {
        final srcLen = await source.length();
        final dstLen = await target.length();
        if (srcLen == dstLen) return target.path;
        final stamp = DateTime.now().millisecondsSinceEpoch;
        target = File('${dir.path}/${stamp}_$safeName');
      }
      await source.copy(target.path);
      return target.path;
    } on Object catch (e) {
      debugPrint('[StoreMediaStorage] error persistiendo archivo: $e');
      return clean;
    }
  }

  /// Persiste en lote una lista de rutas de galería o adjuntos técnicos.
  static Future<List<String>> persistAll(List<String> paths, String productId) async {
    final out = <String>[];
    for (final p in paths) {
      final saved = await persistFile(p, productId);
      if (saved != null && saved.trim().isNotEmpty && !out.contains(saved)) {
        out.add(saved);
      }
    }
    return out;
  }

  /// Toma una foto directa con la cámara del sistema y devuelve su ruta local.
  static Future<String?> capturePhoto() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('capturePhoto');
      return res?['path'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Abre un video o archivo local usando `FileProvider` en Android (`content://`).
  static Future<bool> openMediaFile(String path) async {
    final clean = path.trim();
    if (clean.isEmpty) return false;
    if (Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('openMediaFile', {'path': clean});
        if (ok == true) return true;
      } catch (_) {}
    }
    try {
      return await launchUrl(Uri.file(clean), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Elimina la carpeta de multimedia persistida al borrar un producto o servicio.
  static Future<void> deleteProductMedia(String productId) async {
    final safeId = productId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (safeId.isEmpty) return;
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/nano_store_media/$safeId');
      _thumbCache.removeWhere((key, _) => key.startsWith(dir.path));
      if (await dir.exists()) await dir.delete(recursive: true);
    } on Object catch (e) {
      debugPrint('[StoreMediaStorage] error limpiando multimedia: $e');
    }
  }

  /// Obtiene y cachea con límite LRU la miniatura JPEG real para un video local.
  static Future<String?> getVideoThumbnail(String videoPath) {
    final clean = videoPath.trim();
    if (clean.isEmpty || !Platform.isAndroid) return Future.value(null);
    final cached = _thumbCache.remove(clean);
    if (cached != null) {
      _thumbCache[clean] = cached;
      return Future.value(cached);
    }
    final inFlight = _thumbPending[clean];
    if (inFlight != null) return inFlight;

    final future = () async {
      try {
        final path = await _channel.invokeMethod<String>('videoThumbnail', {'path': clean});
        if (path != null && path.isNotEmpty) {
          _thumbCache[clean] = path;
          if (_thumbCache.length > _maxThumbCache) {
            _thumbCache.remove(_thumbCache.keys.first);
          }
        }
        return path;
      } on Object {
        return null;
      } finally {
        _thumbPending.remove(clean);
      }
    }();
    _thumbPending[clean] = future;
    return future;
  }
}
