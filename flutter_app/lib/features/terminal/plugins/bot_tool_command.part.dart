part of 'bot_plugin.dart';

/// Conecta el comando tool de Terminal al dispatcher gobernado de Nano.
void _registerToolCommand(void Function(String, CmdFn) r, TerminalServices s) {
  r('tool', (args, ctx, out, after) async {
    final sub = args.isNotEmpty ? args.first.toLowerCase() : 'list';
    if (sub == 'run') {
      final hasConfirmFlag =
          args.contains('--confirm') || args.contains('-y');
      final cleanArgs = args
          .skip(1)
          .where((a) => a != '--confirm' && a != '-y')
          .toList();
      if (cleanArgs.isEmpty) {
        out(
          'Uso: tool run <nombre_herramienta> [argumentos...] [--confirm]',
          Ln.stderr,
        );
        return;
      }
      final rawName = cleanArgs.first;
      final toolName = rawName.startsWith('@') && rawName.length > 1
          ? rawName.substring(1)
          : rawName;
      final restArgs = cleanArgs.sublist(1);
      final toolArg = restArgs.isNotEmpty ? restArgs.join(' ') : null;
      final td = s.toolDispatcher;
      if (td == null) {
        out(
          'Despachador de herramientas no disponible en la terminal.',
          Ln.stderr,
        );
        return;
      }
      out('[NanoTool] Ejecutando $toolName...', Ln.info);
      try {
        // Conserva los límites de argumentos del editor para binarios Linux.
        final cli =
            const {'linux.run', 'linux.exec'}.contains(toolName) &&
            restArgs.isNotEmpty;
        final outcome = await td.runToolGuarded(
          ToolCall(
            tool: toolName,
            text: toolArg,
            selector: toolArg,
            args: cli
                ? {'command': restArgs.first, 'arguments': restArgs.sublist(1)}
                : null,
          ),
          humanInitiated: true,
          confirmed: hasConfirmFlag,
        );
        if (outcome.needsConfirmation) {
          out(
            '${outcome.feedback}\nVuelve a ejecutar con --confirm para autorizar.',
            Ln.warn,
          );
        } else if (outcome.executionStatus == ToolExecutionStatus.notExecuted ||
            outcome.executionFailed) {
          out('Error: ${outcome.feedback}', Ln.stderr);
        } else {
          out(outcome.feedback, Ln.success);
          if (outcome.data != null) {
            out(outcome.data.toString(), Ln.stdout);
          }
        }
      } catch (e) {
        out('Fallo al ejecutar $toolName: $e', Ln.stderr);
      }
      return;
    }
    if (sub == 'list') {
      out('=== Catálogo Canónico de Herramientas Nano ===', Ln.header);
      out(
        '  • linux.run             - Invoca un CLI instalado: tool run linux.run git status',
        Ln.info,
      );
      out(
        '  • linux.agy             - Agente autónomo Antigravity CLI en modo headless (NanoShell)',
        Ln.success,
      );
      out(
        '  • mcp.read              - Consulta de sólo lectura vía Model Context Protocol',
        Ln.info,
      );
      out(
        '  • mcp.device            - Interacción con hardware y sensores vía MCP (Requiere confirmación)',
        Ln.warn,
      );
      out(
        '  • browser.navigate      - Apertura y navegación web en Nano Browser',
        Ln.info,
      );
      out(
        '  • browser.inspect_dom   - Lectura segura del árbol DOM activo en Nano Browser',
        Ln.info,
      );
      out(
        '  • browser.fill_form     - Inyección segura de datos en formularios web (Bloquea contraseñas)',
        Ln.warn,
      );
      out(
        '  • browser.click         - Clic verificado sobre elementos DOM (Bloquea compras no autorizadas)',
        Ln.warn,
      );
      out(
        '  • whatsapp.reply        - Envío de respuesta conversacional canalizada',
        Ln.info,
      );
      out(
        'Para ejecutar bots o tools: "bot run <id> <texto>" | "tool run <herramienta> [args]"',
        Ln.system,
      );
    } else {
      out('Uso: tool list | tool run <herramienta> [args]', Ln.info);
    }
  });
}
