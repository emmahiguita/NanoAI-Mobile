// chat_slash_command_router.dart — Comandos deterministas estilo OpenCode/Aether en el Chat.
//
// QUÉ HACE:
// Resuelve al instante (0 tokens LLM) los comandos rápidos `/help`, `!help`, `@help`, `/doctor`,
// `/skills` y `/mcps` directamente desde el compositor del Chat, exponiendo el estado real del
// motor LLM, Accesibilidad, Shizuku, Skills `SKILL.md` y herramientas MCP descubiertas.
//
// CÓMO FUNCIONA:
// Inspecciona el texto normalizado antes del enrutador principal; si coincide, consulta las
// fuentes factuales en vivo (`promptSkillStoreProvider`, `mcpConnectionRegistryProvider`,
// `NanoRuntimeApi`) y devuelve un [ChatMessage] listo para mostrar.
//
// POR QUÉ EXISTE:
// Hace el CLI del Chat fácil de descubrir y auditar en 1 toque, siguiendo el patrón `/doctor`
// y `/` de OpenCode y Aether (< 160 líneas, SRP).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/chat_models.dart';
import '../../../core/services/nano_runtime_api.dart';
import '../../automation/engine/agent_dependencies.dart';
import '../../automation/engine/skills/prompt_skill_provider.dart';
import '../../terminal/agy_bridge_server.dart';
import 'chat_bot_slash_handler.dart';

abstract final class ChatSlashCommandRouter {
  /// Resuelve comandos `/` y `!help`/`@help` sin gastar tokens; devuelve `null` si no aplica.
  static Future<ChatMessage?> tryHandle({
    required String text,
    required Ref ref,
    required bool engineOnline,
    required String activeModel,
  }) async {
    final cmd = text.trim().toLowerCase();
    if (cmd.isEmpty) return null;
    if (cmd == '/help' || cmd == '!help' || cmd == '@help') {
      return _reply(_helpMarkdown());
    }
    if (cmd == '/doctor') {
      return _reply(await _buildDoctorReport(ref, engineOnline: engineOnline, activeModel: activeModel));
    }
    if (cmd == '/skills') {
      return _reply(await _buildSkillsReport(ref));
    }
    if (cmd == '/mcps' || cmd == '/mcp') {
      return _reply(await _buildMcpsReport(ref));
    }
    final botReply = await ChatBotSlashHandler.tryHandle(text: text, ref: ref);
    if (botReply != null) return _reply(botReply);
    return null;
  }

  static ChatMessage _reply(String markdown) => ChatMessage(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    sender: MessageSender.ai,
    text: markdown,
    timestamp: DateTime.now(),
    status: MessageStatus.sent,
    source: MessageSource.model,
  );

  static String _helpMarkdown() => '''
### Comandos CLI de Nano Chat
- **`/doctor`** — Diagnóstico real en vivo (LLM, Accesibilidad, Shizuku, Skills y MCP).
- **`/skills`** — Lista las skills `SKILL.md` activas que se inyectan al Chat.
- **`/mcps`** — Muestra los servidores y herramientas MCP reales descubiertas.
- **`/bot <alias> <orden>`** (o **`/bots`**) — Invoca cualquier agente de Bot Studio desde el Chat.
- **`!<comando>`** — Ejecuta shell Linux/Alpine directo (ej. `!ls -la`, `!pwd`, `!uname -a`).
- **`@mcp call <tool>`** — Invoca una herramienta MCP real (ej. `@mcp call device.diagnostics`).
- **`@linux <cmd>` / `@git status`** — Comandos Linux y Git en tu espacio de trabajo.
- **`@buscar <consulta>`** — Búsqueda web directa · **`@video <orden>`** — Edición de video local.
- **`@chatgpt` / `@gemini` / `@deepseek` / `@claude`** — Consulta directa a asistentes web.
'''.trim();

  static Future<String> _buildDoctorReport(
    Ref ref, {
    required bool engineOnline,
    required String activeModel,
  }) async {
    final api = NanoRuntimeApi.instance;
    final a11y = await api.agentStatus().catchError((_) => null);
    final shizuku = await api.queryShizukuStatus().catchError((_) => <String, dynamic>{});
    final skillStore = ref.read(promptSkillStoreProvider);
    await skillStore.load();
    final skills = skillStore.all();
    final activeSkills = skills.where((s) => s.enabled).length;

    int mcpTools = 0;
    int mcpFailures = 0;
    try {
      final snap = await ref
          .read(mcpConnectionRegistryProvider)
          .ensureToolsDiscovered()
          .timeout(const Duration(seconds: 6));
      mcpTools = snap.tools.length;
      mcpFailures = snap.failures.length;
    } catch (_) {}

    final a11yOk = a11y?['connected'] == true;
    final shizukuOk = shizuku['binderAlive'] == true && shizuku['permissionGranted'] == true;
    final bridge = AgyBridgeServer.instance;
    final modelLabel = activeModel.trim().isEmpty ? 'Sin modelo local seleccionado' : activeModel;
    final isAgy = modelLabel.toLowerCase().contains('agy');
    final llmStatus = isAgy
        ? (bridge.hasEngine || (bridge.accountEmail?.isNotEmpty ?? false)
            ? 'Bridge CLI listo (127.0.0.1:${bridge.port}/v1 · ${bridge.activeModel})'
            : 'Bridge CLI sin modelo/cuenta (descarga 1 modelo en Modelos o inicia sesión /login)')
        : (engineOnline ? 'Activo (`$modelLabel`)' : 'En espera (`$modelLabel`)');

    return '''
### Diagnóstico Nano (`/doctor`)
- **Motor LLM:** $llmStatus
- **Bridge CLI Local:** ${bridge.isRunning ? 'Activo en `http://127.0.0.1:${bridge.port}/v1`' : 'En espera (se inicia al abrir Terminal o usar `agy`)'}
- **Accesibilidad Android:** ${a11yOk ? 'Conectada (lista para QA y automatización)' : 'Desconectada (activar en Ajustes → Accesibilidad)'}
- **Shizuku (UID 2000):** ${shizukuOk ? 'Autorizado y activo' : (shizuku['installed'] == true ? 'Instalado sin autorizar' : 'No instalado (opcional)')}
- **Skills (`SKILL.md`):** $activeSkills activas / ${skills.length} instaladas
- **Herramientas MCP:** $mcpTools descubiertas${mcpFailures > 0 ? ' ($mcpFailures servidores sin respuesta)' : ''}
'''.trim();
  }

  static Future<String> _buildSkillsReport(Ref ref) async {
    final store = ref.read(promptSkillStoreProvider);
    await store.load();
    final all = store.all();
    if (all.isEmpty) {
      return '### Skills (`SKILL.md`)\nNo hay skills importadas todavía. Ábrelas en **Menú → Skills y MCP** para activar o importar.';
    }
    final buf = StringBuffer('### Skills instaladas (${all.length})\n');
    for (final s in all.take(25)) {
      buf.writeln('- **${s.name}** ${s.enabled ? "(activa)" : "(pausada)"} — ${s.description}');
    }
    return buf.toString().trim();
  }

  static Future<String> _buildMcpsReport(Ref ref) async {
    try {
      final snap = await ref
          .read(mcpConnectionRegistryProvider)
          .ensureToolsDiscovered()
          .timeout(const Duration(seconds: 8));
      if (snap.tools.isEmpty) {
        return '### Herramientas MCP\nNo hay herramientas MCP conectadas en este momento. Configura servidores en **Menú → Skills y MCP**.';
      }
      final buf = StringBuffer('### Herramientas MCP reales (${snap.tools.length})\n');
      for (final t in snap.tools.values.take(25)) {
        buf.writeln('- `${t.qualifiedName}` — ${t.description}');
      }
      return buf.toString().trim();
    } catch (e) {
      return '### Herramientas MCP\nNo se pudo consultar el registro MCP ahora: $e';
    }
  }
}
