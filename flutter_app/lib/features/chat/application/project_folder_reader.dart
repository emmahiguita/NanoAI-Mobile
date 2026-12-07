// project_folder_reader.dart — Convierte una carpeta local en contexto de chat.
//
// QUÉ HACE:
// Recorre un proyecto real (código y textos) y produce un único adjunto con el
// árbol de archivos y su contenido, listo para que el modelo razone y programe.
//
// CÓMO FUNCIONA:
// Pila iterativa con poda de carpetas pesadas y cotas estrictas de archivos,
// bytes por archivo y bytes totales; nunca sigue enlaces simbólicos.
//
// POR QUÉ EXISTE:
// Permite trabajar "por proyecto" sin volcar carpetas completas al prompt ni
// arriesgar memoria o tiempos de lectura descontrolados (< 199 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'project_folder_limits.dart';

/// Resultado inmutable de la lectura de una carpeta de proyecto.
class ProjectFolderSnapshot {
  const ProjectFolderSnapshot({
    required this.name,
    required this.content,
    required this.includedFiles,
    required this.omittedFiles,
    required this.omittedSamples,
  });

  final String name;
  final String content;
  final int includedFiles;
  final int omittedFiles;
  final List<String> omittedSamples;
}

/// Lee proyectos locales con cotas explícitas y sin seguir enlaces simbólicos.
class ProjectFolderReader {
  const ProjectFolderReader();

  /// Devuelve árbol + contenido textual de [path] listo para adjuntar al chat.
  Future<ProjectFolderSnapshot> read(String path) async {
    final root = Directory(path);
    if (!await root.exists()) {
      throw const FileSystemException('La carpeta del proyecto no existe.');
    }
    final name = _baseName(path);
    final entries = await _collectFiles(root);
    final included = <(String, String)>[];
    final omitted = <String>[];
    var totalChars = 0;

    for (final (relative, file) in entries) {
      if (included.length >= ProjectFolderLimits.maxFiles ||
          totalChars >= ProjectFolderLimits.maxTotalChars) {
        omitted.add('$relative (límite alcanzado)');
        continue;
      }
      final text = await _readTextFile(file);
      if (text == null) {
        omitted.add('$relative (tipo o tamaño no legible)');
        continue;
      }
      final remaining = ProjectFolderLimits.maxTotalChars - totalChars;
      final clipped = text.length > remaining ? text.substring(0, remaining) : text;
      included.add((relative, clipped));
      totalChars += clipped.length;
      if (clipped.length < text.length) {
        omitted.add('$relative (recortado por límite total)');
      }
    }

    final buffer = StringBuffer()
      ..writeln('[Proyecto local: $name]')
      ..writeln('Raíz: $path')
      ..writeln('Archivos incluidos: ${included.length}')
      ..writeln()
      ..writeln('Árbol:');
    for (final (relative, _) in included) {
      buffer.writeln('- $relative');
    }
    for (final sample in omitted.take(ProjectFolderLimits.maxListedOmissions)) {
      buffer.writeln('- Omitido: $sample');
    }
    buffer.writeln();
    buffer.writeln('Contenido:');
    for (final (relative, text) in included) {
      buffer
        ..writeln('### archivo: $relative')
        ..writeln(text)
        ..writeln();
    }
    return ProjectFolderSnapshot(
      name: name,
      content: buffer.toString().trimRight(),
      includedFiles: included.length,
      omittedFiles: omitted.length,
      omittedSamples: omitted.take(ProjectFolderLimits.maxListedOmissions).toList(growable: false),
    );
  }

  /// Recorre con pila explícita para poder podar carpetas antes de entrar.
  Future<List<(String, File)>> _collectFiles(Directory root) async {
    final found = <(String, File)>[];
    final pending = <Directory>[root];
    final rootPrefix = '${root.absolute.path}${Platform.pathSeparator}';
    while (pending.isNotEmpty) {
      final dir = pending.removeLast();
      List<FileSystemEntity> children;
      try {
        children = await dir.list(followLinks: false).toList();
      } catch (_) {
        continue;
      }
      children.sort((a, b) => a.path.compareTo(b.path));
      for (final entity in children) {
        if (entity is Directory) {
          final name = _baseName(entity.path);
          if (!ProjectFolderLimits.skippedDirectories.contains(name)) {
            pending.add(entity);
          }
          continue;
        }
        if (entity is! File) continue;
        final fileName = _baseName(entity.path);
        if (ProjectFolderLimits.skippedFileNames.contains(fileName)) continue;
        if (!_isTextFile(fileName)) continue;
        final relative = entity.path.startsWith(rootPrefix)
            ? entity.path.substring(rootPrefix.length)
            : fileName;
        found.add((relative.replaceAll(Platform.pathSeparator, '/'), entity));
        if (found.length >= ProjectFolderLimits.maxFiles * 4) return found;
      }
    }
    return found;
  }

  /// Rechaza extensiones sin texto útil; la extensión manda sobre el contenido.
  bool _isTextFile(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0 || dot == fileName.length - 1) return false;
    final extension = fileName.substring(dot + 1).toLowerCase();
    return ProjectFolderLimits.textExtensions.contains(extension);
  }

  /// Lee solo texto UTF-8 sin bytes nulos; cualquier error se reporta como omisión.
  Future<String?> _readTextFile(File file) async {
    try {
      final length = await file.length();
      if (length == 0 || length > ProjectFolderLimits.maxFileBytes) return null;
      final bytes = await file.readAsBytes();
      if (bytes.contains(0)) return null;
      final text = utf8.decode(bytes, allowMalformed: true).trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// Nombre final de la ruta con separadores de Windows o POSIX.
  static String _baseName(String path) {
    final parts = path.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty);
    return parts.isEmpty ? path : parts.last;
  }
}
