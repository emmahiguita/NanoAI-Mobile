// ignore_for_file: deprecated_member_use

/// Terminal output types — shared between terminal_core and command_dispatcher.
enum Ln { prompt, stdout, stderr, success, info, warn, system, header }

class TL {
  final String text;
  final Ln type;
  const TL(this.text, this.type);
}

/// Command handler signature
typedef CmdFn =
    dynamic Function(
      List<String> args,
      TerminalCtx ctx,
      void Function(String, Ln) out,
      void Function(Duration, void Function()) after,
    );

/// Canonical set of commands with real (non-simulated) implementations.
/// Single source of truth shared by terminal_core and CommandDispatcher.
/// Both modules use this constant for O(1) membership checks.
const realCommands = {
  'ls',
  'cat',
  'echo',
  'mkdir',
  'touch',
  'rm',
  'cp',
  'mv',
  'wc',
  'grep',
  'find',
  'pwd',
  'cd',
  'head',
  'tail',
  'sort',
  'uniq',
  'cut',
  'tr',
  'stat',
  'file',
  'which',
  'xargs',
  'tee',
  'ln',
  'readlink',
  'realpath',
  'dirname',
  'basename',
  'chmod',
  'chown',
  'chgrp',
  'rmdir',
  'du',
  'df',
  'sync',
  'test',
  'expr',
  'true',
  'false',
  'yes',
  'seq',
  'sleep',
  'clear',
  'reset',
  'env',
  'printenv',
  'printf',
  'id',
  'whoami',
  'uname',
  'hostname',
  'uptime',
  'date',
  'cal',
  'dmesg',
  'watch',
  'ps',
  'kill',
  'pgrep',
  'pkill',
  'pidof',
  'top',
  'free',
  'vmstat',
  'iotop',
  'wget',
  'ping',
  'netstat',
  'nslookup',
  'ifconfig',
  'route',
  'arp',
  'nc',
  'tar',
  'gzip',
  'gunzip',
  'bzip2',
  'bunzip2',
  'xz',
  'unxz',
  'unzip',
  'zip',
  'vi',
  'sed',
  'awk',
  'diff',
  'patch',
  'cmp',
};

/// Contenedor de contexto de sesión de terminal: entorno, aliases y cwd.
///
/// QUÉ HACE: conserva las variables de entorno, aliases y directorio actual
/// compartidos entre el registro de comandos y el despachador.
/// POR QUÉ: se eliminaron los antiguos stubs sin lógica (`StubProc`, `StubPkg`,
/// `StubContainer`, `StubPlugin`) porque toda ejecución usa procesos reales.
class TerminalCtx {
  final Map<String, String> env = {
    'HOME': '/home/nanoai',
    'USER': 'nanoai',
    'PATH': '/usr/bin:/bin:/system/bin:/system/xbin',
    'SHELL': '/bin/nanosh',
    'LANG': 'en_US.UTF-8',
    'ANDROID_ROOT': '/system',
    'ANDROID_DATA': '/data',
  };
  final Map<String, String> aliases = {
    'll': 'ls -la',
    'gs': 'git status',
    'gp': 'git push',
    '..': 'cd ..',
  };
  String cwd = '/home/nanoai';
}

/// Result of a shell command execution. Shared between ShellExecutor,
/// IBinExecutor, and all consumers. Immutable value type.
class ShellResult {
  final String stdout;
  final String stderr;
  final int exitCode;
  const ShellResult({
    required this.stdout,
    required this.stderr,
    required this.exitCode,
  });
}
