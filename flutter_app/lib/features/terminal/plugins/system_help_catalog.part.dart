part of 'system_plugin.dart';

/// Catálogo de ayuda agrupada del comando `help` de la terminal.
///
/// QUÉ HACE: imprime los grupos reales de comandos disponibles en la sesión.
/// POR QUÉ: separa los datos del catálogo de la lógica de ejecución del plugin
/// para mantener `system_plugin.dart` por debajo de 200 líneas (SRP).
const Map<String, List<String>> _systemHelpGroups = {
  'Sistema': [
    'help',
    'clear',
    'status',
    'dashboard',
    'date',
    'whoami',
    'uname',
    'hostname',
    'uptime',
    'id',
    'env',
    'export',
    'alias',
    'source',
    'which',
    'true',
    'false',
    'sleep',
    'desktop',
  ],
  'Archivos': [
    'ls',
    'cat',
    'cd',
    'pwd',
    'cp',
    'mv',
    'rm',
    'mkdir',
    'touch',
    'chmod',
    'chown',
    'ln',
    'echo',
    'wc',
    'grep',
    'find',
    'head',
    'tail',
    'sort',
    'uniq',
    'cut',
    'tr',
    'du',
    'stat',
    'basename',
    'dirname',
    'nl',
    'tree',
    'diff',
  ],
  'Procesos': ['ps', 'kill', 'htop', 'pstree', 'jobs', 'sudo', '!'],
  'Red': [
    'net',
    'pcap',
    'ipinfo',
    'ssh',
    'git',
    'curl',
    'wget',
    'scp',
    'rsync',
    'sshd',
    'wifi',
    'share',
    'host',
    'battery',
  ],
  'Paquetes': ['pkg', 'apt', 'pip', 'npm', 'cargo', 'gem'],
  'Monitor': [
    'free',
    'df',
    'top',
    'netstat',
    'ss',
    'lsof',
    'vmstat',
    'iotop',
    'dmesg',
    'battery',
  ],
  'IA': ['ai', 'infer', 'tune', 'gpu', 'nvtop'],
  'DevOps': ['docker', 'kali', 'bootstrap', 'script', 'crontab', 'watch'],
  'Terminal': [
    'pty',
    'bash',
    'toybox',
    'vim',
    'nano',
    'python',
    'htop',
    'man',
    'clear',
  ],
  'Extras': ['weather', 'code'],
};

/// Renderiza la guía resumida de comandos disponibles en la salida de consola.
void _printSystemHelp(void Function(String, Ln) o) {
  o('Comandos disponibles:', Ln.header);
  for (final g in _systemHelpGroups.entries) {
    o('  ${g.key}:', Ln.info);
    o('    ${g.value.join(", ")}', Ln.stdout);
  }
  o('', Ln.stdout);
  o('Prefijo !: ash -c con BusyBox real (Nanoshell FFI)', Ln.info);
  o('bootstrap: instala rootfs Termux', Ln.info);
}
