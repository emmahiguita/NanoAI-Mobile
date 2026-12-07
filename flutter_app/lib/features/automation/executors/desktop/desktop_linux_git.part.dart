part of 'desktop_linux_automation_executor.dart';

/// Operaciones Git del ejecutor de escritorio.
mixin _DesktopLinuxGit on _DesktopLinuxBase {
  @override
  Future<LinuxActionResult<String>> gitStatus(
    String repoPath, {
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final repo = _resolveRepo(repoPath);
      final result = await _git.status(repo);
      if (!result.ok) {
        return _fail(result.output, watch.elapsed, 'git.status');
      }
      return _ok(result.output, result.output, watch.elapsed, 'git.status');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'git.status');
    }
  }

  @override
  Future<LinuxActionResult<String>> gitDiff(
    String repoPath, {
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final repo = _resolveRepo(repoPath);
      final result = await _git.diff(repo);
      if (!result.ok) {
        return _fail(result.output, watch.elapsed, 'git.diff');
      }
      return _ok(result.output, result.output, watch.elapsed, 'git.diff');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'git.diff');
    }
  }

  @override
  Future<LinuxActionResult<String>> gitLog(
    String repoPath, {
    int limit = 10,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final repo = _resolveRepo(repoPath);
      final result = await _git.log(repo, limit: limit.clamp(1, 50));
      if (!result.ok) {
        return _fail(result.output, watch.elapsed, 'git.log');
      }
      return _ok(result.output, result.output, watch.elapsed, 'git.log');
    } on ProjectPathException catch (error) {
      return _fail(error.message, watch.elapsed, 'git.log');
    }
  }
}
