import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/features/models/data/desktop_model_storage_scanner.dart';
import 'package:nanoai/features/models/domain/detected_model.dart';
import 'package:nanoai/features/models/domain/model_storage_repository.dart';

/// Implementación real sobre el canal `com.nanoai/model_storage` (Kotlin) o scanner nativo en PC.
///
/// El escaneo (walk del árbol SAF en Android o directorios `models/` en PC)
/// verifica cabeceras binarias sin cargar los pesos completos en memoria.
class ChannelModelStorageRepository implements ModelStorageRepository {
  const ChannelModelStorageRepository();

  static const _channel = MethodChannel(NanoRuntimeChannels.modelStorage);
  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  Future<String?> pickTree() async {
    if (_isDesktop) return DesktopModelStorageScanner.defaultModelsDir();
    if (Platform.isIOS) return _iosModelsDir();
    try {
      return await _channel.invokeMethod<String>('pickTree');
    } on PlatformException {
      // "pick_pending": selector anterior aún abierto — sin cambios.
      return null;
    }
  }

  @override
  Future<String?> persistedTree() async {
    if (_isDesktop) return DesktopModelStorageScanner.defaultModelsDir();
    if (Platform.isIOS) return _iosModelsDir();
    return await _channel.invokeMethod<String>('persistedTree');
  }

  @override
  Future<List<DetectedModel>> scan() async {
    if (_isDesktop) return DesktopModelStorageScanner.scanDesktopModels();
    if (Platform.isIOS) return _scanIosSandboxModels();
    final raw = await _channel.invokeMethod<List<dynamic>>('scan');
    if (raw == null) {
      throw StateError('storage tree no concedido');
    }
    return [
      for (final item in raw) _fromMap((item as Map).cast<String, Object?>()),
    ];
  }

  @override
  Future<String?> openFd(String uri) async {
    if (_isDesktop || Platform.isIOS) {
      final parsed = Uri.tryParse(uri);
      return (parsed != null && parsed.scheme == 'file')
          ? parsed.toFilePath()
          : uri;
    }
    return await _channel.invokeMethod<String>('openFd', {'uri': uri});
  }

  @override
  Future<List<DetectedModel>> scanAll() async {
    if (_isDesktop) return DesktopModelStorageScanner.scanDesktopModels();
    if (Platform.isIOS) return _scanIosSandboxModels();
    final raw = await _channel.invokeMethod<List<dynamic>>('scanAll');
    if (raw == null) {
      throw StateError('acceso a todos los archivos no concedido');
    }
    return [
      for (final item in raw) _fromMap((item as Map).cast<String, Object?>()),
    ];
  }

  @override
  Future<bool> hasAllFilesAccess() async {
    if (_isDesktop || Platform.isIOS) return true;
    return await _channel.invokeMethod<bool>('hasAllFilesAccess') ?? false;
  }

  @override
  Future<bool> requestAllFilesAccess() async {
    if (_isDesktop || Platform.isIOS) return true;
    try {
      return await _channel.invokeMethod<bool>('requestAllFilesAccess') ??
          false;
    } on PlatformException {
      // "pending": solicitud anterior aún abierta — el permiso no cambió.
      return false;
    }
  }

  /// Resuelve y crea la carpeta de modelos dentro del sandbox seguro de iOS.
  static Future<String> _iosModelsDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/models');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  /// Escanea modelos .gguf en el sandbox de iOS (Support/models y Documents) sin permisos extra.
  static Future<List<DetectedModel>> _scanIosSandboxModels() async {
    final dirs = <Directory>[
      Directory(await _iosModelsDir()),
      await getApplicationDocumentsDirectory(),
    ];
    final found = <DetectedModel>[];
    final seen = <String>{};
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final lower = entity.path.toLowerCase();
        if (!lower.endsWith('.gguf') || !seen.add(entity.path)) continue;
        final size = await entity.length();
        if (size <= 0) continue;
        found.add(
          DetectedModel(
            name: entity.uri.pathSegments.last,
            sizeBytes: size,
            uri: entity.path,
            path: entity.path,
            format: DetectedModelFormat.gguf,
            magicOk: true,
          ),
        );
      }
    }
    return found;
  }

  DetectedModel _fromMap(Map<String, Object?> map) {
    final format = switch (map['format'] as String? ?? '') {
      'gguf' => DetectedModelFormat.gguf,
      'safetensors' => DetectedModelFormat.safetensors,
      'onnx' => DetectedModelFormat.onnx,
      _ => DetectedModelFormat.onnx,
    };
    return DetectedModel(
      name: map['name'] as String? ?? 'desconocido',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? -1,
      uri: map['uri'] as String? ?? '',
      format: format,
      magicOk: map['magicOk'] as bool? ?? false,
      path: map['path'] as String?,
    );
  }
}
