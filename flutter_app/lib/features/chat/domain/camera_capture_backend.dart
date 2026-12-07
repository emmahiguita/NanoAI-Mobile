import 'package:flutter/services.dart';

import '../../../core/services/nano_runtime_api.dart';

/// Resultado factual de una foto escrita por la cámara del sistema.
class CapturedPhoto {
  const CapturedPhoto({
    required this.path,
    required this.name,
    required this.sizeBytes,
    this.pageCount = 1,
    this.previewImagePath,
    this.pagePaths = const [],
  });

  final String path;
  final String name;
  final int sizeBytes;
  final int pageCount;
  final String? previewImagePath;
  final List<String> pagePaths;
}

/// Puerto inyectable: la UI no depende directamente de Android ni de plugins.
abstract interface class CameraCaptureBackend {
  Future<CapturedPhoto?> capturePhoto();
  Future<CapturedPhoto?> scanDocument();
}

/// Adaptador Android sin peso binario: delega en ACTION_IMAGE_CAPTURE y ML Kit Document Scanner.
class AndroidCameraCaptureBackend implements CameraCaptureBackend {
  const AndroidCameraCaptureBackend({
    MethodChannel channel = const MethodChannel(
      NanoRuntimeChannels.mediaCapture,
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  @override
  Future<CapturedPhoto?> capturePhoto() => _invokeCapture('capturePhoto');

  @override
  Future<CapturedPhoto?> scanDocument() => _invokeCapture('scanDocument');

  Future<CapturedPhoto?> _invokeCapture(String method) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(method);
      if (raw == null) return null;
      final path = raw['path'];
      final name = raw['name'];
      final size = raw['sizeBytes'];
      if (path is! String || name is! String || size is! num || size <= 0) {
        return null;
      }
      final pages = raw['pageCount'];
      final preview = raw['previewImagePath'];
      final rawPagePaths = raw['pagePaths'];
      final pagePaths = rawPagePaths is List
          ? rawPagePaths.whereType<String>().toList()
          : const <String>[];
      return CapturedPhoto(
        path: path,
        name: name,
        sizeBytes: size.toInt(),
        pageCount: pages is num ? pages.toInt() : 1,
        previewImagePath: preview is String ? preview : null,
        pagePaths: pagePaths,
      );
    } on PlatformException catch (e) {
      throw StateError(e.message ?? 'No se pudo completar la captura (${e.code})');
    } on MissingPluginException {
      return null;
    }
  }
}
