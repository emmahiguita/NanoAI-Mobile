// android_camera_capture_backend.dart — Adaptador Android de infraestructura para CameraCaptureBackend.
//
// QUÉ HACE:
// Implementa [CameraCaptureBackend] invocando `capturePhoto` sobre el canal nativo
// `com.nanoai/media_capture` (`MediaStore.ACTION_IMAGE_CAPTURE` + `FileProvider`).
//
// CÓMO FUNCIONA:
// Traduce el mapa nativo `{path, name, sizeBytes}` en un objeto de dominio [CapturedPhoto].
//
// POR QUÉ:
// Desacopla `MethodChannel` fuera de `features/chat/domain/` (Clean Architecture, < 60 líneas).
library;

import 'package:flutter/services.dart';

import '../../../core/services/nano_runtime_api.dart';
import '../domain/camera_capture_backend.dart';

class AndroidCameraCaptureBackend implements CameraCaptureBackend {
  const AndroidCameraCaptureBackend({
    MethodChannel channel = const MethodChannel(
      NanoRuntimeChannels.mediaCapture,
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  @override
  Future<CapturedPhoto?> capturePhoto() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'capturePhoto',
      );
      if (raw == null) return null;
      final path = raw['path'];
      final name = raw['name'];
      final size = raw['sizeBytes'];
      if (path is! String || name is! String || size is! num || size <= 0) {
        return null;
      }
      return CapturedPhoto(path: path, name: name, sizeBytes: size.toInt());
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
