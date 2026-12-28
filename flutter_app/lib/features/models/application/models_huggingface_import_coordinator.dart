// models_huggingface_import_coordinator.dart — Coordinador de importación GGUF desde Hugging Face.
// QUÉ HACE: Inspecciona, descarga, valida cabecera GGUF y persiste importaciones de Hugging Face.
// CÓMO FUNCIONA: Usa HuggingFaceGgufImportService y SharedPreferences para recordar rutas locales.
// POR QUÉ: Desacopla la importación remota de ModelsNotifier y mantiene < 199 líneas.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/hugging_face_gguf_import_service.dart';
import '../domain/detected_model.dart';

const huggingFaceImportsPrefKey = 'nanoai_huggingface_gguf_imports';

/// Orquesta la inspección, descarga verificada y persistencia de GGUF desde Hugging Face.
class ModelsHuggingFaceImportCoordinator {
  final HuggingFaceGgufImportService _importer;
  bool _importing = false;

  ModelsHuggingFaceImportCoordinator({HuggingFaceGgufImportService? importer})
    : _importer = importer ?? const HuggingFaceGgufImportService();

  Future<List<HuggingFaceGgufArtifact>> inspectLink(String url) =>
      _importer.inspect(url);

  /// Descarga un artefacto GGUF verificado y lo registra en SharedPreferences.
  Future<DetectedModel> importArtifact({
    required HuggingFaceGgufArtifact artifact,
    required String? configuredDir,
    required Future<String?> Function() defaultDirGetter,
    void Function(double progress)? onProgress,
  }) async {
    if (_importing) {
      throw StateError('Ya hay una importación de Hugging Face en curso.');
    }
    _importing = true;
    try {
      final directory = configuredDir ?? await defaultDirGetter();
      if (directory == null || directory.isEmpty) {
        throw StateError('No se pudo encontrar la carpeta local de modelos.');
      }
      await Directory(directory).create(recursive: true);
      final safeRepo = artifact.repoId.replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final safeFile = artifact.fileName.replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '_',
      );
      final fileName = '${safeRepo}__$safeFile';
      final destination = '$directory${Platform.pathSeparator}$fileName';
      if (await File(destination).exists()) {
        throw StateError('Ese archivo ya existe en la carpeta de modelos.');
      }

      final path = await _importer.download(
        artifact: artifact,
        destinationPath: destination,
        onProgress: onProgress,
      );
      final file = File(path);
      final length = await file.length();
      final isLiteRt = artifact.isLiteRt;
      if (!isLiteRt && !await _hasGgufMagic(file, length)) {
        await file.delete();
        throw const FormatException(
          'El archivo descargado no tiene una cabecera GGUF válida.',
        );
      }

      return DetectedModel(
        name: fileName,
        sizeBytes: length,
        uri: file.uri.toString(),
        format: isLiteRt ? DetectedModelFormat.litert : DetectedModelFormat.gguf,
        magicOk: true,
        path: file.path,
      );
    } finally {
      _importing = false;
    }
  }

  /// Lee desde preferencias las importaciones GGUF que aún existen y son válidas en disco.
  Future<List<DetectedModel>> readSavedImports(SharedPreferences prefs) async {
    final models = <DetectedModel>[];
    for (final raw
        in prefs.getStringList(huggingFaceImportsPrefKey) ?? const []) {
      try {
        final data = jsonDecode(raw);
        if (data is! Map<String, dynamic>) continue;
        final path = data['path'] as String?;
        if (path == null) continue;
        final file = File(path);
        if (!await file.exists()) continue;
        final length = await file.length();
        final isLiteRt = path.toLowerCase().endsWith('.litertlm');
        if (!isLiteRt && !await _hasGgufMagic(file, length)) continue;
        models.add(
          DetectedModel(
            name: data['name'] as String? ?? file.uri.pathSegments.last,
            sizeBytes: length,
            uri: file.uri.toString(),
            format: isLiteRt ? DetectedModelFormat.litert : DetectedModelFormat.gguf,
            magicOk: true,
            path: path,
          ),
        );
      } catch (error) {
        debugPrint('[models] Importación HF guardada inválida: $error');
      }
    }
    return models;
  }

  /// Persiste la lista actual de modelos importados desde Hugging Face.
  Future<void> saveImports(
    SharedPreferences prefs,
    List<DetectedModel> imports,
  ) async {
    await prefs.setStringList(
      huggingFaceImportsPrefKey,
      imports
          .where((m) => m.path != null)
          .map(
            (m) => jsonEncode({
              'name': m.name,
              'sizeBytes': m.sizeBytes,
              'path': m.path,
            }),
          )
          .toList(),
    );
  }

  /// Fusiona dos listas de modelos detectados deduplicando por ruta o URI.
  List<DetectedModel> mergeDetected(
    List<DetectedModel> first,
    List<DetectedModel> second,
  ) {
    final byPath = <String, DetectedModel>{};
    for (final model in [...first, ...second]) {
      byPath[model.path ?? model.uri] = model;
    }
    return byPath.values.toList(growable: false);
  }

  Future<bool> _hasGgufMagic(File file, int length) async {
    if (length < 24) return false;
    final magic = await file.openRead(0, 4).first;
    return magic.length >= 4 &&
        magic[0] == 0x47 &&
        magic[1] == 0x47 &&
        magic[2] == 0x55 &&
        magic[3] == 0x46;
  }
}
