part of 'desktop_linux_automation_executor.dart';

/// Procesos y ejecución estructurada del ejecutor de escritorio.
mixin _DesktopLinuxProcess on _DesktopLinuxBase {
  @override
  Future<LinuxActionResult<List<LinuxProcessInfo>>> listProcesses({
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    final result = Platform.isWindows
        ? await _process.run(
            'tasklist',
            ['/FO', 'CSV', '/NH'],
            timeout: timeout ?? const Duration(seconds: 10),
          )
        : await _process.run(
            'ps',
            ['-eo', 'pid=,pcpu=,rss=,comm='],
            timeout: timeout ?? const Duration(seconds: 10),
          );
    if (!result.ok) {
      return _fail<List<LinuxProcessInfo>>(
        result.stderr.isEmpty ? result.stdout : result.stderr,
        watch.elapsed,
        'process.list',
      );
    }
    final processes = Platform.isWindows
        ? _parseTasklist(result.stdout)
        : _parsePs(result.stdout);
    return _ok<List<LinuxProcessInfo>>(
      processes,
      '${processes.length} procesos',
      watch.elapsed,
      'process.list',
    );
  }

  List<LinuxProcessInfo> _parseTasklist(String raw) {
    final output = <LinuxProcessInfo>[];
    final row = RegExp(r'"([^"]*)","(\d+)","[^"]*","[^"]*","([^"]*)"');
    for (final line in raw.split('\n')) {
      final match = row.firstMatch(line);
      if (match == null) continue;
      final kb = int.tryParse(match.group(3)!.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      output.add(LinuxProcessInfo(
        pid: int.tryParse(match.group(2)!) ?? -1,
        command: match.group(1)!,
        memoryKb: kb,
      ));
      if (output.length >= 80) break;
    }
    return output;
  }

  List<LinuxProcessInfo> _parsePs(String raw) {
    final output = <LinuxProcessInfo>[];
    for (final line in raw.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length < 4) continue;
      output.add(LinuxProcessInfo(
        pid: int.tryParse(parts[0]) ?? -1,
        cpuPercent: double.tryParse(parts[1]) ?? 0,
        memoryKb: int.tryParse(parts[2]) ?? 0,
        command: parts.sublist(3).join(' '),
      ));
      if (output.length >= 80) break;
    }
    return output;
  }

  @override
  Future<LinuxActionResult<LinuxProcessHandle>> startTracked(
    String command,
    List<String> arguments, {
    required String trackTag,
    String? workDir,
    Map<String, String>? environment,
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    final cwd = workDir == null || workDir.trim().isEmpty
        ? _requireRoot()
        : _resolve(workDir, write: false);
    try {
      final process = await Process.start(
        command,
        arguments,
        workingDirectory: cwd,
        environment: environment,
        runInShell: false,
      );
      _tracked[trackTag] = process;
      process.exitCode.whenComplete(() => _tracked.remove(trackTag));
      return _ok<LinuxProcessHandle>(
        LinuxProcessHandle(
          trackTag: trackTag,
          command: command,
          arguments: arguments,
          startedAt: DateTime.now(),
        ),
        'proceso iniciado',
        watch.elapsed,
        'process.start',
      );
    } on ProcessException catch (error) {
      return _fail<LinuxProcessHandle>(error.message, watch.elapsed, 'process.start');
    }
  }

  @override
  Future<LinuxActionResult<bool>> stopTracked(String trackTag) async {
    final watch = Stopwatch()..start();
    final process = _tracked.remove(trackTag);
    if (process == null) {
      return _fail<bool>('No hay proceso con tag "$trackTag".', watch.elapsed, 'process.stop');
    }
    try {
      process.kill();
      return _ok<bool>(true, 'proceso detenido', watch.elapsed, 'process.stop');
    } catch (error) {
      return _fail<bool>('$error', watch.elapsed, 'process.stop');
    }
  }

  @override
  Future<LinuxActionResult<String>> executeStructured(
    String executable,
    List<String> arguments, {
    String? cwd,
    Map<String, String>? environment,
    Duration? timeout,
    Future<LinuxVerificationDetail> Function(LinuxActionResult<void> rawResult)? customVerifier,
  }) async {
    final watch = Stopwatch()..start();
    final workDir = cwd == null || cwd.trim().isEmpty
        ? _requireRoot()
        : _resolve(cwd, write: false);
    final result = await _process.run(
      executable,
      arguments,
      cwd: workDir,
      environment: environment,
      timeout: timeout ?? const Duration(seconds: 60),
    );
    final text = result.stdout.trim();
    final error = result.stderr.trim();
    if (!result.ok) {
      return _fail<String>(
        error.isEmpty ? (result.timedOut ? 'timeout' : 'código ${result.exitCode}') : error,
        watch.elapsed,
        'exec',
      );
    }
    return _ok<String>(text.isEmpty ? error : text, text, watch.elapsed, 'exec');
  }
}
