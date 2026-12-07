import '../terminal_types.dart';
import '../terminalservices.dart';

part 'system_help_catalog.part.dart';

/// Plugin de comandos de sistema de la terminal (help, clear, identidad, entorno).
///
/// QUÉ HACE: registra comandos básicos de inspección del dispositivo, entorno
/// y utilidades POSIX ligeras sobre el mapa de comandos de la sesión.
/// CÓMO FUNCIONA: consulta identidad real del dispositivo en [TerminalServices]
/// sin inventar arquitectura ni uptime si faltan datos del kernel.
class SystemPlugin {
  /// Registra los comandos de sistema en el mapa activo de la terminal.
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    r('help', (a, c, o, af) => _printSystemHelp(o));
    r('clear', (a, c, o, af) => s.onClear());
    r('desktop', (a, c, o, af) {
      if (s.mounted) s.onNavigate('/desktop');
    });

    r(
      'date',
      (a, c, o, af) => o(
        a.contains('--utc')
            ? DateTime.now().toUtc().toIso8601String().substring(0, 19)
            : DateTime.now().toString().substring(0, 19),
        Ln.stdout,
      ),
    );

    r('whoami', (a, c, o, af) {
      final uid = s.deviceId?['uid'] as int?;
      o(uid != null ? 'u0_a$uid' : (c.env['USER'] ?? 'nanoai'), Ln.stdout);
    });

    r('uname', (a, c, o, af) {
      final d = s.deviceId;
      if (d == null) {
        o('uname: identidad del dispositivo no disponible', Ln.stderr);
        return;
      }
      final sys = d['uname_sysname'] as String? ?? 'Linux';
      final host = d['hostname'] as String? ?? 'localhost';
      final rel = d['uname_release'] as String? ?? 'unknown';
      final arch = d['uname_machine'] as String? ?? 'unknown';
      if (a.contains('-a')) {
        o('$sys $host $rel $arch GNU/Linux', Ln.stdout);
      } else if (a.contains('-r')) {
        o(rel, Ln.stdout);
      } else if (a.contains('-m')) {
        o(arch, Ln.stdout);
      } else if (a.contains('-n')) {
        o(host, Ln.stdout);
      } else {
        o(sys, Ln.stdout);
      }
    });

    r(
      'hostname',
      (a, c, o, af) =>
          o((s.deviceId?['hostname'] as String?) ?? 'localhost', Ln.stdout),
    );

    r('uptime', (a, c, o, af) {
      final sec = s.deviceId?['uptimeSec'] as double?;
      if (sec == null) {
        o('uptime: no disponible (sin identity del device)', Ln.stderr);
        return;
      }
      final d = (sec / 86400).floor();
      final h = ((sec % 86400) / 3600).floor();
      final m = ((sec % 3600) / 60).floor();
      o(
        'up ${d > 0 ? '$d days, ' : ''}$h:${m.toString().padLeft(2, '0')}',
        Ln.stdout,
      );
    });

    r('id', (a, c, o, af) {
      final d = s.deviceId;
      final uid = d?['uid'] as int?;
      if (uid == null) {
        o('id: identidad del dispositivo no disponible', Ln.stderr);
        return;
      }
      final gid = d?['gid'] as int?;
      final groups = d?['groups'] as String?;
      final gidStr = gid != null ? ' gid=$gid(u0_a$gid)' : '';
      final groupsStr = groups != null && groups.isNotEmpty
          ? ' groups=$groups'
          : '';
      o('uid=$uid(u0_a$uid)$gidStr$groupsStr', Ln.stdout);
    });

    r(
      'env',
      (a, c, o, af) => a.isEmpty
          ? c.env.forEach((k, v) => o('$k=$v', Ln.stdout))
          : o('${a[0]}=${c.env[a[0]] ?? ""}', Ln.stdout),
    );

    r('export', (a, c, o, af) {
      if (a.isEmpty) return;
      final expr = a.join(' ');
      final sep = expr.indexOf('=');
      if (sep > 0) {
        final key = expr.substring(0, sep).trim();
        final value = expr.substring(sep + 1);
        c.env[key] = value;
        o('$key=$value', Ln.success);
      }
    });

    r('alias', (a, c, o, af) {
      if (a.isEmpty) {
        c.aliases.forEach((k, v) => o('$k=$v', Ln.stdout));
        return;
      }
      final expr = a.join(' ');
      final sep = expr.indexOf('=');
      if (sep > 0) {
        final key = expr.substring(0, sep).trim();
        final value = expr.substring(sep + 1);
        c.aliases[key] = value;
        o('$key=$value', Ln.success);
      }
    });

    r('which', (a, c, o, af) {}); // delegado a realCommands (BusyBox/rootfs)

    r('type', (a, c, o, af) {
      if (a.isEmpty) {
        o('type: uso: type <comando>', Ln.stderr);
        return;
      }
      final name = a[0];
      if (realCommands.contains(name)) {
        o('$name es un comando real (BusyBox/rootfs)', Ln.stdout);
      } else if (c.aliases.containsKey(name)) {
        o('$name es un alias de ${c.aliases[name]}', Ln.stdout);
      } else if (c.env.containsKey(name)) {
        o('$name es una variable de entorno', Ln.stdout);
      } else {
        o('type: $name no encontrado', Ln.stderr);
      }
    });

    r('sleep', (a, c, o, af) {
      final sec = double.tryParse(a.isNotEmpty ? a[0] : '0') ?? 0;
      s.after(Duration(milliseconds: (sec * 1000).round()), () {});
    });

    r('true', (a, c, o, af) {});
    r('false', (a, c, o, af) => o('', Ln.stderr));
  }
}
