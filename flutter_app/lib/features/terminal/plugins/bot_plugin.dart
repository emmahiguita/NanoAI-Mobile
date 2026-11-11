// bot_plugin.dart — Plugin de comandos agénticos y bots para la terminal de Nano.
//
// QUÉ HACE:
// Conecta la terminal PTY con el repositorio de bots (BotRepository), el despachador
// agéntico (BotAgentDispatcher), el cliente LLM enrutado (RoutedLlmEngineClient) y el
// catálogo canónico de herramientas de NanoAI.
//
// CÓMO FUNCIONA:
// Registra los comandos "bot" y "tool" en el registro de la terminal (CommandRegistry).
// Al invocar "bot run <id> <texto>", inyecta tanto `toolDispatcher` como `llmEngine`
// para ejecutar herramientas reales o razonar con el modelo local activo (< 199 líneas).
library;

import '../../../core/services/llm_engine_client.dart';
import '../terminal_types.dart';
import '../terminalservices.dart';
import '../../automation/application/bot/bot_repository.dart';
import '../../automation/domain/bot/bot_event.dart';
import '../../automation/engine/execution/tool_call.dart';
import '../../automation/engine/bot/bot_agent_dispatcher.dart';

/// Plugin de terminal para la administración y ejecución de bots de Nano.
class BotPlugin {
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    r('bot', (args, ctx, out, after) async {
      final sub = args.isNotEmpty ? args.first.toLowerCase() : 'list';
      final repo = BotRepository.instance;

      switch (sub) {
        case 'list':
          out('=== Bots Configurados en Nano ===', Ln.header);
          final bots = await repo.listBots();
          if (bots.isEmpty) {
            out('  (No hay bots registrados)', Ln.info);
            return;
          }
          for (final b in bots) {
            final state = b.enabled ? 'Activo' : 'Inactivo';
            out('  • [${b.id}] ${b.name}', b.enabled ? Ln.success : Ln.warn);
            out('    Rol: ${b.role.label} | Canales: ${b.channels.join(", ")} | Estado: $state', Ln.info);
          }
          out('Uso: bot run <id> <mensaje> | bot info <id>', Ln.system);
          break;

        case 'info':
          if (args.length < 2) {
            out('Uso: bot info <id_del_bot>', Ln.stderr);
            return;
          }
          final bot = await repo.getBot(args[1]);
          if (bot == null) {
            out('Bot no encontrado con id "${args[1]}". Usa "bot list".', Ln.stderr);
            return;
          }
          out('=== Detalle del Bot: ${bot.name} ===', Ln.header);
          out('  ID: ${bot.id}', Ln.info);
          out('  Rol: ${bot.role.label}', Ln.info);
          out('  Descripción: ${bot.description}', Ln.info);
          out('  Objetivo: ${bot.goal}', Ln.info);
          out('  Canales: ${bot.channels.join(", ")}', Ln.info);
          out('  Skills asociadas: ${bot.skillIds.isEmpty ? "(ninguna)" : bot.skillIds.join(", ")}', Ln.info);
          out('  Permisos: Linux=${bot.permissions.allowLinuxExec}, UI=${bot.permissions.allowAndroidUiAutomation}, Web=${bot.permissions.allowBrowserAutomation}, Mensajería=${bot.permissions.allowMessagingSend}', Ln.info);
          break;

        case 'run':
          if (args.length < 3) {
            out('Uso: bot run <id_del_bot> <mensaje a procesar...>', Ln.stderr);
            return;
          }
          final botId = args[1];
          final text = args.sublist(2).join(' ');
          final bot = await repo.getBot(botId);
          if (bot == null) {
            out('Bot no encontrado con id "$botId". Usa "bot list".', Ln.stderr);
            return;
          }
          out('[NanoBot:${bot.name}] Procesando mensaje...', Ln.header);
          final event = BotEvent(
            id: 'term_${DateTime.now().millisecondsSinceEpoch}',
            type: BotEventType.message,
            channel: bot.channels.isNotEmpty ? bot.channels.first : 'terminal',
            senderId: 'terminal_user',
            senderName: 'Usuario Terminal',
            payload: {'text': text, 'source': 'terminal'},
            timestamp: DateTime.now(),
          );

          try {
            final td = s.toolDispatcher;
            final engine = s.getEngine();
            final dispatcher = BotAgentDispatcher(
              toolDispatcher: td,
              llmEngine: engine is LLMEngineClient ? engine : null,
            );
            final res = await dispatcher.dispatch(bot: bot, event: event);
            if (res.isSuccess) {
              out(res.responseMessage, Ln.stdout);
              if (res.executedTools.isNotEmpty) {
                out('Herramientas ejecutadas: ${res.executedTools.join(", ")}', Ln.info);
              }
              out('Completado en ${res.executionDurationMs}ms.', Ln.success);
            } else {
              out('Error al ejecutar bot: ${res.responseMessage}', Ln.stderr);
            }
          } catch (e) {
            out('Fallo en el despacho agéntico: $e', Ln.stderr);
          }
          break;

        default:
          out('Comando bot desconocido: "$sub"', Ln.stderr);
          out('Uso: bot list | bot info <id> | bot run <id> <mensaje>', Ln.info);
          break;
      }
    });

    r('tool', (args, ctx, out, after) async {
      final sub = args.isNotEmpty ? args.first.toLowerCase() : 'list';
      if (sub == 'run') {
        if (args.length < 2) {
          out('Uso: tool run <nombre_herramienta> [argumentos...]', Ln.stderr);
          return;
        }
        final toolName = args[1];
        final toolArg = args.length > 2 ? args.sublist(2).join(' ') : null;
        final td = s.toolDispatcher;
        if (td == null) {
          out('Despachador de herramientas no disponible en la terminal.', Ln.stderr);
          return;
        }
        out('[NanoTool] Ejecutando $toolName...', Ln.info);
        try {
          final outcome = await td.runToolGuarded(
            ToolCall(
              tool: toolName,
              text: toolArg,
              selector: toolArg,
            ),
            humanInitiated: true,
            confirmed: true,
          );
          if (outcome.executionFailed) {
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
        out('  • linux.agy             - Agente autónomo Antigravity CLI en modo headless (NanoShell)', Ln.success);
        out('  • mcp.read              - Consulta de sólo lectura vía Model Context Protocol', Ln.info);
        out('  • mcp.device            - Interacción con hardware y sensores vía MCP (Requiere confirmación)', Ln.warn);
        out('  • browser.navigate      - Apertura y navegación web en Nano Browser', Ln.info);
        out('  • browser.inspect_dom   - Lectura segura del árbol DOM activo en Nano Browser', Ln.info);
        out('  • browser.fill_form     - Inyección segura de datos en formularios web (Bloquea contraseñas)', Ln.warn);
        out('  • browser.click         - Clic verificado sobre elementos DOM (Bloquea compras no autorizadas)', Ln.warn);
        out('  • whatsapp.reply        - Envío de respuesta conversacional canalizada', Ln.info);
        out('Para ejecutar bots o tools: "bot run <id> <texto>" | "tool run <herramienta> [args]"', Ln.system);
      } else {
        out('Uso: tool list | tool run <herramienta> [args]', Ln.info);
      }
    });
  }
}
