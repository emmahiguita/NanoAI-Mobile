import 'terminal_manual_cli_pages.dart';
import 'terminal_manual_core_pages.dart';
import 'terminal_manual_file_pages.dart';
import 'terminal_manual_net_pages.dart';
import 'terminal_types.dart';

/// Manual completo de uso y referencia de comandos para NanoTerminal.
///
/// Soporta consulta por categorías (`help <categoría>`) y páginas de manual
/// detalladas para cada comando (`man <comando>`).
class TerminalManual {
  const TerminalManual._();

  static const Map<String, List<String>> categories = {
    'sistema': [
      'help', 'man', 'clear', 'date', 'whoami', 'uname', 'hostname', 'uptime',
      'id', 'env', 'export', 'alias', 'which', 'type', 'desktop', 'sleep',
      'true', 'false',
    ],
    'archivos': [
      'ls', 'cd', 'pwd', 'mkdir', 'touch', 'cp', 'mv', 'rm', 'cat', 'head',
      'tail', 'grep', 'find', 'tree', 'diff', 'wc', 'source', 'chmod', 'stat',
      'basename', 'dirname',
    ],
    'ia': ['ai', 'infer', 'tune', 'gpu', 'nvtop'],
    'cli': ['agy', 'opencode', 'codex', 'cuenta', 'mcp', 'skill'],
    'devops': [
      'docker', 'kali', 'crontab', 'watch', 'script', 'plugin', 'bootstrap',
    ],
    'red': [
      'wifi', 'battery', 'weather', 'ping', 'ipinfo', 'curl', 'wget', 'share', 'sshd',
    ],
    'monitor': ['free', 'df', 'top', 'ps', 'kill', 'dmesg', 'vmstat', 'iotop'],
    'paquetes': ['pkg', 'apt', 'pip', 'npm', 'cargo', 'gem'],
    'terminal': ['pty', 'bash', 'toybox', 'vim', 'nano', 'python', 'htop'],
  };

  static TerminalManualPage? _findPage(String cmd) =>
      kTerminalManualCliPages[cmd] ??
      kTerminalManualCorePages[cmd] ??
      kTerminalManualFilePages[cmd] ??
      kTerminalManualNetPages[cmd];

  /// Renderiza el índice general o la categoría solicitada por `help`.
  static void printHelp(List<String> args, void Function(String, Ln) out) {
    if (args.isEmpty) {
      out('═══ MANUAL Y REFERENCIA DE NANO TERMINAL ═══', Ln.header);
      out('Usa "help <categoría>" para ver los comandos de un grupo:', Ln.info);
      for (final entry in categories.entries) {
        final catTitle = entry.key.toUpperCase();
        out('  ▸ $catTitle: ${entry.value.join(", ")}', Ln.stdout);
      }
      out('', Ln.stdout);
      out('Comandos destacados:', Ln.header);
      out('  agy / opencode   → Abrir CLI de desarrollo conectado a Nano', Ln.info);
      out('  help cli         → Ver manual de CLI, cuentas y SkillMCP', Ln.info);
      out('  ai <pregunta>    → Consultar al modelo LLM local', Ln.info);
      out('  tune             → Benchmark TPS y optimización de RAM', Ln.info);
      out('  kali shell       → Abrir terminal Kali Linux ARM64', Ln.info);
      out('  docker run       → Ejecutar contenedores aislados', Ln.info);
      out(
        '  man <comando>    → Ver manual detallado con sintaxis y ejemplos',
        Ln.info,
      );
      out(
        '  ! <comando>      → Ejecutar en ash con BusyBox real (ej: !ls -la)',
        Ln.info,
      );
      return;
    }

    final query = args.first.toLowerCase();
    final group = categories[query];
    if (group != null) {
      out('═══ CATEGORÍA: ${query.toUpperCase()} ═══', Ln.header);
      for (final cmd in group) {
        final page = _findPage(cmd);
        if (page != null) {
          out('• $cmd', Ln.success);
          out('  ${page.desc}', Ln.stdout);
          out('  Uso: ${page.usage}', Ln.info);
          out('  Ejemplo: ${page.example}', Ln.system);
        } else {
          out('• $cmd', Ln.stdout);
        }
      }
      return;
    }

    printMan([query], out);
  }

  /// Renderiza la página de manual específica para un comando (`man <cmd>`).
  static void printMan(List<String> args, void Function(String, Ln) out) {
    if (args.isEmpty) {
      out(
        'man: especifica el comando a consultar. Ej: "man ai", "man docker"',
        Ln.stderr,
      );
      return;
    }

    final cmd = args.first.toLowerCase();
    final page = _findPage(cmd);
    if (page == null) {
      out(
        'man: no hay manual específico para "$cmd". Usa "help" para ver la lista.',
        Ln.stderr,
      );
      return;
    }

    out(
      '╔═══════════════════════════════════════════════════════════════╗',
      Ln.header,
    );
    out('  MANUAL DE COMANDO: ${cmd.toUpperCase()}', Ln.header);
    out(
      '╚═══════════════════════════════════════════════════════════════╝',
      Ln.header,
    );
    out('DESCRIPCIÓN:', Ln.info);
    out('  ${page.desc}', Ln.stdout);
    out('', Ln.stdout);
    out('SINTAXIS:', Ln.info);
    out('  ${page.usage}', Ln.success);
    out('', Ln.stdout);
    out('EJEMPLOS DE USO:', Ln.info);
    out('  ${page.example}', Ln.system);
  }
}
