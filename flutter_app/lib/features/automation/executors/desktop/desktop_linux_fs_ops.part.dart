part of 'desktop_linux_automation_executor.dart';

/// Eliminación, copia, movimiento y metadatos del ejecutor de escritorio.
mixin _DesktopLinuxFsOps on _DesktopLinuxBase {
  @override
  Future<LinuxActionResult<bool>> removePath(
    String path, {
    bool recursive = false,
    bool verifyDeleted = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final target = _resolve(path, write: true);
      final type = await FileSystemEntity.type(target);
      if (type == FileSystemEntityType.notFound) {
        return _fail('No existe "$target".', watch.elapsed, 'fs.remove');
      }
      if (type == FileSystemEntityType.directory) {
        await Directory(target).delete(recursive: recursive);
      } else {
        await File(target).delete();
      }
      if (verifyDeleted && await FileSystemEntity.type(target) != FileSystemEntityType.notFound) {
        return _fail('El elemento sigue existiendo.', watch.elapsed, 'fs.remove');
      }
      return _ok(true, 'eliminado', watch.elapsed, 'fs.remove');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.remove');
    } on FileSystemException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.remove');
    }
  }

  @override
  Future<LinuxActionResult<bool>> copyPath(
    String source,
    String destination, {
    bool verifyTarget = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final from = _resolve(source, write: false);
      final to = _resolve(destination, write: true);
      await _copyEntity(from, to);
      if (verifyTarget && await FileSystemEntity.type(to) == FileSystemEntityType.notFound) {
        return _fail('El destino no existe tras copiar.', watch.elapsed, 'fs.copy');
      }
      return _ok(true, 'copiado', watch.elapsed, 'fs.copy');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.copy');
    } on FileSystemException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.copy');
    }
  }

  @override
  Future<LinuxActionResult<bool>> movePath(
    String source,
    String destination, {
    bool verifyTarget = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final from = _resolve(source, write: true);
      final to = _resolve(destination, write: true);
      try {
        await File(from).rename(to);
      } on FileSystemException {
        await _copyEntity(from, to);
        final type = await FileSystemEntity.type(from);
        if (type == FileSystemEntityType.directory) {
          await Directory(from).delete(recursive: true);
        } else {
          await File(from).delete();
        }
      }
      if (verifyTarget && await FileSystemEntity.type(to) == FileSystemEntityType.notFound) {
        return _fail('El destino no existe tras mover.', watch.elapsed, 'fs.move');
      }
      return _ok(true, 'movido', watch.elapsed, 'fs.move');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.move');
    } on FileSystemException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.move');
    }
  }

  @override
  Future<LinuxActionResult<LinuxFileEntry>> statPath(
    String path, {
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final target = _resolve(path, write: false);
      final stat = await FileStat.stat(target);
      if (stat.type == FileSystemEntityType.notFound) {
        return _fail('No existe "$target".', watch.elapsed, 'fs.stat');
      }
      return _ok(
        LinuxFileEntry(
          path: target,
          name: p.basename(target),
          type: _fileTypeOf(stat.type),
          sizeBytes: stat.size,
          permissions: stat.modeString(),
          modifiedAt: stat.modified,
        ),
        'stat ok',
        watch.elapsed,
        'fs.stat',
      );
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'fs.stat');
    }
  }
}

/// Copia recursiva tolerante a archivos y carpetas.
Future<void> _copyEntity(String from, String to) async {
  final type = await FileSystemEntity.type(from, followLinks: false);
  if (type == FileSystemEntityType.directory) {
    await Directory(to).create(recursive: true);
    await for (final entity in Directory(from).list(followLinks: false)) {
      await _copyEntity(entity.path, p.join(to, p.basename(entity.path)));
    }
    return;
  }
  await File(to).parent.create(recursive: true);
  await File(from).copy(to);
}
