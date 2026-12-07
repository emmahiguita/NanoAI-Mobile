part of 'desktop_linux_automation_executor.dart';

/// Empaquetado tar/tar.gz del ejecutor de escritorio.
mixin _DesktopLinuxArchive on _DesktopLinuxBase {
  @override
  Future<LinuxActionResult<bool>> createTar(
    String sourcePath,
    String tarPath, {
    bool gzip = true,
    bool verifyIntegrity = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final source = _resolve(sourcePath, write: false);
      final tar = _resolve(tarPath, write: true);
      await File(tar).parent.create(recursive: true);
      final result = await _process.run(
        'tar',
        [
          if (gzip) '-czf' else '-cf',
          tar,
          '-C',
          p.dirname(source),
          p.basename(source),
        ],
        timeout: timeout ?? const Duration(seconds: 120),
      );
      if (!result.ok) {
        return _fail(
          result.stderr.isEmpty ? result.stdout : result.stderr,
          watch.elapsed,
          'archive.create',
        );
      }
      if (verifyIntegrity && !await File(tar).exists()) {
        return _fail('El tar no existe tras crearlo.', watch.elapsed, 'archive.create');
      }
      return _ok(true, 'archivo creado', watch.elapsed, 'archive.create');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'archive.create');
    }
  }

  @override
  Future<LinuxActionResult<bool>> extractTar(
    String tarPath,
    String targetDir, {
    bool gzip = true,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final tar = _resolve(tarPath, write: false);
      final target = _resolve(targetDir, write: true);
      await Directory(target).create(recursive: true);
      final result = await _process.run(
        'tar',
        [
          if (gzip) '-xzf' else '-xf',
          tar,
          '-C',
          target,
        ],
        timeout: timeout ?? const Duration(seconds: 120),
      );
      if (!result.ok) {
        return _fail(
          result.stderr.isEmpty ? result.stdout : result.stderr,
          watch.elapsed,
          'archive.extract',
        );
      }
      return _ok(true, 'archivo extraído', watch.elapsed, 'archive.extract');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'archive.extract');
    }
  }
}
