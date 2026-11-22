import 'dart:io';

import 'real_fs_file_cmds.dart';
import 'real_fs_host_runner.dart';
import 'real_fs_mutate_cmds.dart';
import 'real_fs_paths.dart';
import 'real_fs_text_cmds.dart';
import 'terminal_types.dart';

/// Shell de filesystem REAL — sin simulación, binarios Linux reales primero.
///
/// Qué hace: enruta cada comando al binario real del host (Linux/macOS) o a
/// su implementación real sobre `dart:io` (Windows/fallback), manteniendo un
/// sandbox lógico con `cwd` seguro.
/// Cómo funciona: delega rutas a [RealFsPathResolver], procesos a
/// [RealFsHostRunner], lectura/creación a [RealFsFileCommands], mutaciones a
/// [RealFsMutateCommands] y utilidades de texto/sistema a [RealFsTextCommands].
class RealFsShell {
  RealFsShell({required String root}) : _paths = RealFsPathResolver(root: root) {
    _fileCmds = RealFsFileCommands(_paths);
    _mutateCmds = RealFsMutateCommands(_paths);
    _textCmds = RealFsTextCommands(_paths);
  }

  final RealFsPathResolver _paths;
  final _host = RealFsHostRunner();
  late final RealFsFileCommands _fileCmds;
  late final RealFsMutateCommands _mutateCmds;
  late final RealFsTextCommands _textCmds;
  final Set<String> _activeSources = {};

  /// Cwd lógico (estilo Unix). Empieza en `/`.
  String get cwd => _paths.cwd;
  set cwd(String value) => _paths.cwd = value;

  static String? get hostSh => RealFsHostRunner.hostSh;
  bool get hasRealShell => _host.hasRealShell;

  Map<String, String> get _env => {
        'TERM': 'dumb',
        'PWD': cwd,
        ...Platform.environment,
      };

  static const supported = {
    'mkdir', 'touch', 'ls', 'cat', 'wc', 'grep', 'find', 'head', 'tail',
    'cp', 'mv', 'rm', 'cd', 'pwd', 'echo', 'expr', 'seq', 'basename',
    'dirname', 'tree', 'diff', 'source', 'id', 'chmod', 'df', 'free',
  };

  static const _noHostBinary = {'cd', 'pwd', 'source', 'tree', 'vi'};

  bool supports(String name) => supported.contains(name);

  String resolve(String p) => _paths.resolve(p);
  String logical(String real) => _paths.logical(real);
  void killActiveProcess() => _host.killActiveProcess();

  /// Ejecuta [cmd] completo con `sh -c` real del host (pipes, redirección).
  Future<void> runShell(
    String cmd, {
    required void Function(String, Ln) out,
  }) =>
      _host.runShell(cmd: cmd, workDir: resolve('.'), env: _env, out: out);

  /// Ejecuta [name] con [args] y emite por [out].
  Future<void> run(
    String name,
    List<String> args, {
    required void Function(String, Ln) out,
  }) async {
    void o(String t) => out(t, Ln.stdout);
    void e(String t) => out(t, Ln.stderr);

    if (hasRealShell && !_noHostBinary.contains(name)) {
      final bin = await _host.resolveBinary(name);
      if (bin != null) {
        await _host.runBinary(
          bin: bin,
          name: name,
          args: args,
          workDir: resolve('.'),
          env: _env,
          out: out,
        );
        return;
      }
    }

    try {
      switch (name) {
        case 'mkdir': _fileCmds.mkdir(args, e);
        case 'touch': _fileCmds.touch(args, e);
        case 'ls': _fileCmds.ls(args, o, e);
        case 'cat': _fileCmds.cat(args, o, e);
        case 'wc': _fileCmds.wc(args, o, e);
        case 'grep': _fileCmds.grep(args, o, e);
        case 'find': _fileCmds.find(args, o, e);
        case 'head': _fileCmds.headTail(args, o, e, head: true);
        case 'tail': _fileCmds.headTail(args, o, e, head: false);
        case 'cp': _mutateCmds.cp(args, e);
        case 'mv': _mutateCmds.mv(args, e);
        case 'rm': _mutateCmds.rm(args, e);
        case 'cd': _paths.cd(args, e);
        case 'pwd': o(cwd);
        case 'echo': o(args.join(' '));
        case 'expr': _textCmds.expr(args, o, e);
        case 'seq': _textCmds.seq(args, o, e);
        case 'basename': _textCmds.basenameDirname(args, o, e, base: true);
        case 'dirname': _textCmds.basenameDirname(args, o, e, base: false);
        case 'tree': _textCmds.tree(args, o, e);
        case 'diff': _textCmds.diff(args, o, e);
        case 'source': await _source(args, o, e);
        case 'id': e('id: identidad del dispositivo no disponible');
        case 'chmod': e('chmod: requiere rootfs (sin binarios en este host)');
        case 'df': _textCmds.df(e);
        case 'free': _textCmds.free(o, e);
        default: e('$name: no disponible (fallback dart:io no lo soporta)');
      }
    } catch (err) {
      e('$name: $err');
    }
  }

  /// Ejecuta secuencialmente cada línea de un script con protección anti-bucle.
  Future<void> _source(
    List<String> args,
    void Function(String) o,
    void Function(String) e,
  ) async {
    if (args.isEmpty) {
      e('source: falta archivo');
      return;
    }
    final path = resolve(args[0]);
    final f = File(path);
    if (!f.existsSync()) {
      e('source: ${args[0]}: No such file or directory');
      return;
    }
    if (!_activeSources.add(path)) {
      e('source: recursión detectada en ${args[0]}');
      return;
    }
    try {
      for (final raw in f.readAsStringSync().split('\n')) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final parts = line.split(RegExp(r'\s+'));
        final cmdName = parts[0];
        final rest = parts.length > 1 ? parts.sublist(1) : <String>[];
        if (!supports(cmdName)) {
          e('source: $cmdName: no disponible');
          continue;
        }
        await run(cmdName, rest, out: (t, ty) => ty == Ln.stdout ? o(t) : e(t));
      }
    } finally {
      _activeSources.remove(path);
    }
  }
}
