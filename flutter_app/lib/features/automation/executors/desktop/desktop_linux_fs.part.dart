part of 'desktop_linux_automation_executor.dart';

/// Lectura y escritura de archivos del ejecutor de escritorio.
mixin _DesktopLinuxFs on _DesktopLinuxBase {
  @override
  Future<LinuxActionResult<List<LinuxFileEntry>>> listFiles(
    String path, {
    bool recursive = false,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final target = _resolve(path, write: false);
      final dir = Directory(target);
      if (!await dir.exists()) {
        return _fail('No existe el directorio "$target".', watch.elapsed, 'fs.list');
      }
      final entries = <LinuxFileEntry>[];
      final queue = <Directory>[dir];
      while (queue.isNotEmpty && entries.length < 500) {
        final current = queue.removeLast();
        try {
          await for (final entity in current.list(followLinks: false)) {
            final stat = await entity.stat();
            final type = await FileSystemEntity.type(entity.path, followLinks: false);
            entries.add(LinuxFileEntry(
              path: entity.path,
              name: p.basename(entity.path),
              type: _fileTypeOf(type),
              sizeBytes: stat.size,
              permissions: stat.modeString(),
              modifiedAt: stat.modified,
            ));
            if (recursive && entity is Directory) queue.add(entity);
            if (entries.length >= 500) break;
          }
        } on FileSystemException {
          // Directorio ilegible: se omite.
        }
      }
      return _ok(entries, '${entries.length} entradas', watch.elapsed, 'fs.list');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.list');
    }
  }

  @override
  Future<LinuxActionResult<String>> readFile(
    String path, {
    int? maxBytes,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final target = await ProjectPathPolicy.resolveRealInside(_requireRoot(), path);
      final file = File(target);
      if (!await file.exists()) {
        return _fail('No existe el archivo "$target".', watch.elapsed, 'fs.read');
      }
      final limit = maxBytes ?? 256 * 1024;
      final bytes = await file.readAsBytes();
      final slice = bytes.length > limit ? bytes.sublist(0, limit) : bytes;
      final text = utf8.decode(slice, allowMalformed: true);
      return _ok(text, text, watch.elapsed, 'fs.read');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.read');
    }
  }

  @override
  Future<LinuxActionResult<bool>> writeFile(
    String path,
    String content, {
    bool verifyWritten = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final target = _resolve(path, write: true);
      final file = File(target);
      await file.parent.create(recursive: true);
      await file.writeAsString(content, flush: true);
      if (verifyWritten) {
        final written = await file.readAsString();
        if (written != content) {
          return _fail(
            'La escritura no coincide con el contenido solicitado.',
            watch.elapsed,
            'fs.write',
          );
        }
      }
      return _ok(true, 'escrito ${content.length} caracteres', watch.elapsed, 'fs.write');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.write');
    } on FileSystemException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.write');
    }
  }
}

/// Traduce el tipo del sistema a [LinuxFileType].
LinuxFileType _fileTypeOf(FileSystemEntityType type) {
  return switch (type) {
    FileSystemEntityType.file => LinuxFileType.file,
    FileSystemEntityType.directory => LinuxFileType.directory,
    FileSystemEntityType.link => LinuxFileType.symlink,
    _ => LinuxFileType.unknown,
  };
}
