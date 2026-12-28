/// QUÉ HACE:
/// Extrae solicitudes explícitas o implícitas de herramientas desde un [BotEvent].
///
/// CÓMO FUNCIONA:
/// Inspecciona primero `payload['tool']` y luego prefijos/comandos estructurados
/// (`dom`, `@agy`, `@url`, `@buscar`, `linux:`, `cmd:`) para construir un [ToolCall].
///
/// POR QUÉ:
/// Mantiene [BotAgentDispatcher] enfocado en la orquestación y bajo el límite de 200 líneas.
library;

import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import 'bot_domain_tool_extractor.dart';
import 'bot_execution_result.dart';

abstract final class BotToolCallExtractor {
  /// Identifica si el evento requiere invocar una herramienta explícita o por intención.
  static ToolCall? extract(BotEvent event) {
    final payload = event.payload;
    final pending = payload['pending_call'];
    if (pending is Map) {
      final tool = pending['tool']?.toString().trim() ?? '';
      if (tool.isNotEmpty) {
        final rawArgs = pending['args'];
        return ToolCall(
          tool: tool,
          text: pending['text']?.toString(),
          selector: pending['selector']?.toString(),
          args: rawArgs is Map
              ? rawArgs.map((k, v) => MapEntry(k.toString(), v))
              : null,
        );
      }
    }
    if (payload.containsKey('tool')) {
      final args = payload['args'];
      return ToolCall(
        tool: payload['tool']?.toString() ?? '',
        args: args is Map<String, Object?> ? args : null,
      );
    }
    final text = event.textContent.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (lower == 'dom' ||
        lower == '@dom' ||
        lower == 'browser.inspect_dom' ||
        lower.startsWith('inspecciona dom')) {
      return const ToolCall(tool: 'browser.inspect_dom');
    }
    final domainCall = BotDomainToolExtractor.extract(text, lower);
    if (domainCall != null) return domainCall;
    if (lower.startsWith('@agy ') ||
        lower.startsWith('agy ') ||
        lower.startsWith('agy:')) {
      final prompt = text
          .replaceFirst(RegExp(r'^(@?agy:?)\s*', caseSensitive: false), '')
          .trim();
      if (prompt.isNotEmpty) return ToolCall(tool: 'linux.agy', text: prompt);
    }
    if (lower.startsWith('@url ') ||
        lower.startsWith('url:') ||
        lower.startsWith('abre http') ||
        lower.startsWith('abrir http')) {
      final match = RegExp(
        r'https?://\S+',
        caseSensitive: false,
      ).firstMatch(text);
      final raw = text.replaceFirst(RegExp(r'^(@?url:?)\s*', caseSensitive: false), '').trim();
      final url = match?.group(0) ?? (raw.isNotEmpty ? raw.split(RegExp(r'\s+')).first : '');
      if (url.isNotEmpty) return ToolCall(tool: 'browser.navigate', text: url);
    }
    if (lower.startsWith('@buscar ') ||
        lower.startsWith('busca ') ||
        lower.startsWith('buscar ')) {
      final q = text
          .replaceFirst(
            RegExp(r'^(@?busca[r]?)\s+', caseSensitive: false),
            '',
          )
          .trim();
      if (q.isNotEmpty) return ToolCall(tool: 'browser.search', text: q);
    }
    if (lower.startsWith('@audit_web ') ||
        lower.startsWith('audit_web:') ||
        lower.startsWith('seguridad:')) {
      final url = text
          .replaceFirst(
            RegExp(r'^(@?audit_web:?|seguridad:)\s*', caseSensitive: false),
            '',
          )
          .trim();
      if (url.isNotEmpty) {
        return ToolCall(tool: 'browser.audit_security', text: url);
      }
    }
    if (lower == 'ias' || lower == 'ias:' || lower == '@ias' || lower == 'proveedores:') {
      return const ToolCall(tool: 'browser.ai.providers');
    }
    final aiMatch = RegExp(
      r'^(@?ia|gemini|chatgpt|claude|deepseek):\s*(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(text);
    if (aiMatch != null) {
      final rawProv = aiMatch.group(1)!.toLowerCase().replaceFirst('@', '');
      final prompt = aiMatch.group(2)!.trim();
      final provider = rawProv == 'ia' ? 'auto' : rawProv;
      if (prompt.isNotEmpty) {
        return ToolCall(
          tool: 'browser.ai.ask',
          text: prompt,
          args: {'provider': provider, 'prompt': prompt},
        );
      }
    }
    if (lower.startsWith('abrir_ia:')) {
      final prov = text.substring(text.indexOf(':') + 1).trim().toLowerCase();
      return ToolCall(
        tool: 'browser.ai.open',
        args: {'provider': prov.isEmpty ? 'gemini' : prov},
      );
    }
    if (lower.startsWith('alpine:')) {
      final cmd = text.substring(text.indexOf(':') + 1).trim();
      if (cmd.isNotEmpty) {
        return ToolCall(
          tool: 'linux.run',
          text: cmd,
          args: const {'distro': 'alpine'},
        );
      }
    }
    if (lower.startsWith('linux:') || lower.startsWith('cmd:')) {
      final cmd = text.substring(text.indexOf(':') + 1).trim();
      if (cmd.isNotEmpty) return ToolCall(tool: 'linux.run', text: cmd);
    }
    if (lower.startsWith('@telegram ') || lower.startsWith('telegram:')) {
      final rest = text
          .replaceFirst(RegExp(r'^(@?telegram:?)\s*', caseSensitive: false), '')
          .trim();
      if (rest.isNotEmpty) {
        final parts = rest.split(RegExp(r'\s+'));
        final contact = parts.first;
        final msg = parts.length > 1 ? parts.sublist(1).join(' ') : '';
        return ToolCall(
          tool: msg.isEmpty ? 'telegram.open_chat' : 'telegram.send_message',
          args: {'contact': contact, if (msg.isNotEmpty) 'text': msg},
        );
      }
    }
    return null;
  }

  /// Serializa el primer [ToolCall] pendiente de confirmación en un resultado previo.
  static Map<String, Object?>? pendingPayloadFrom(BotExecutionResult? res) {
    final call = res?.toolOutcomes
        .where((o) => o.needsConfirmation && o.pendingCall != null)
        .map((o) => o.pendingCall!)
        .firstOrNull;
    if (call == null) return null;
    return {
      'tool': call.tool,
      if (call.text != null) 'text': call.text,
      if (call.selector != null) 'selector': call.selector,
      if (call.args != null) 'args': call.args,
    };
  }
}
