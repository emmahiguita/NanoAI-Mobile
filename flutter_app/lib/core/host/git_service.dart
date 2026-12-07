import 'host_process.dart';

/// Resultado de una operación Git del host.
class GitResult {
  const GitResult({required this.ok, required this.output});

  final bool ok;
  final String output;
}

/// Ejecuta operaciones Git locales sobre el proyecto activo.
///
/// **QUÉ HACE:** Encapsula `git` con argumentos explícitos y salida acotada.
/// **CÓMO FUNCIONA:** Usa [HostProcess] con `-C <root>`; nunca interpreta
/// credenciales ni ejecuta hooks interactivos.
/// **POR QUÉ:** El agente necesita estado/diff/log/commit sin abrir bash libre.
class GitService {
  const GitService({this.process = const HostProcess()});

  final HostProcess process;

  Future<GitResult> _run(
    String root,
    List<String> args, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final result = await process.run(
      'git',
      ['-C', root, ...args],
      timeout: timeout,
    );
    final text = result.stdout.trim();
    final error = result.stderr.trim();
    return GitResult(
      ok: result.ok,
      output: error.isEmpty ? text : (text.isEmpty ? error : '$text\n$error'),
    );
  }

  Future<GitResult> status(String root) =>
      _run(root, ['status', '--short', '--branch']);

  Future<GitResult> diff(String root, {bool staged = false}) =>
      _run(root, ['diff', if (staged) '--staged']);

  Future<GitResult> log(String root, {int limit = 10}) =>
      _run(root, ['log', '--oneline', '-n', '$limit']);

  Future<GitResult> branch(String root) =>
      _run(root, ['branch', '--all', '--no-color']);

  Future<GitResult> remotes(String root) => _run(root, ['remote', '-v']);

  /// Añade todos los cambios y crea un commit local.
  Future<GitResult> commit(String root, String message) async {
    final clean = message.trim();
    if (clean.isEmpty) {
      return const GitResult(ok: false, output: 'El mensaje de commit está vacío.');
    }
    final status = await _run(root, ['status', '--porcelain']);
    final risky = status.output
        .split('\n')
        .where((line) => RegExp(
          r'(^|[\s/])\.env|id_rsa|\.pem$|\.key$|credential',
          caseSensitive: false,
        ).hasMatch(line))
        .take(5)
        .toList();
    if (risky.isNotEmpty) {
      return GitResult(
        ok: false,
        output:
            'Commit bloqueado: posibles secretos en ${risky.join(', ')}. '
            'Añádelos a .gitignore o retíralos antes de continuar.',
      );
    }
    final add = await _run(root, ['add', '-A']);
    if (!add.ok) return add;
    return _run(root, ['commit', '-m', clean], timeout: const Duration(seconds: 60));
  }

  /// Clona un repositorio en [target], que debe ser una ruta nueva.
  Future<GitResult> clone(String url, String target) async {
    final cleanUrl = url.trim();
    final allowed = cleanUrl.startsWith('https://') ||
        cleanUrl.startsWith('ssh://') ||
        cleanUrl.startsWith('git@');
    if (!allowed) {
      return const GitResult(
        ok: false,
        output: 'URL no permitida: usa https://, ssh:// o git@.',
      );
    }
    final result = await process.run(
      'git',
      ['clone', '--depth', '1', cleanUrl, target],
      timeout: const Duration(minutes: 3),
    );
    return GitResult(
      ok: result.ok,
      output: result.ok
          ? 'Repositorio clonado en $target.'
          : (result.stderr.trim().isEmpty ? result.stdout.trim() : result.stderr.trim()),
    );
  }
}
