/// QUÉ HACE:
/// Extrae comandos directos de dominio (DevTools, catálogo, inventario, citas,
/// memoria, cálculo determinista, lógica y MCP) desde texto en Bot Studio.
///
/// CÓMO FUNCIONA:
/// Evalúa prefijos explícitos (`devtools`, `catalogo:`, `stock:`, `citas:`,
/// `memoria:`, `recordar:`, `calcular:`, `logica:`, `mcp:`) y construye el
/// [ToolCall] correspondiente respetando las reglas RBAC de cada bot.
///
/// POR QUÉ EXISTE:
/// Permite operar `Auditor Web`, `Nano Ventas`, `Analista Documental` y
/// `Conector Externo` en 1 toque sin depender de un LLM cargado (< 120L SRP).
library;

import '../execution/agent_tool_dispatcher.dart';

abstract final class BotDomainToolExtractor {
  /// Resuelve un comando de dominio en [ToolCall] o devuelve `null` si no aplica.
  static ToolCall? extract(String text, String lower) {
    if (lower == 'devtools' ||
        lower == '@devtools' ||
        lower == 'red_web' ||
        lower == 'browser.inspect_services') {
      return const ToolCall(tool: 'browser.inspect_services');
    }
    if (lower == 'catalogo' ||
        lower == 'catalogo:' ||
        lower.startsWith('catalogo:')) {
      final q = _afterColon(text);
      return ToolCall(tool: 'catalog.search', args: {'query': q});
    }
    if (lower.startsWith('precio:')) {
      final product = _afterColon(text);
      return ToolCall(tool: 'catalog.getPrice', args: {'product': product});
    }
    if (lower == 'stock' ||
        lower == 'stock:' ||
        lower.startsWith('stock:') ||
        lower == 'inventario' ||
        lower == 'inventario:' ||
        lower.startsWith('inventario:')) {
      final product = _afterColon(text);
      return ToolCall(tool: 'inventory.check', args: {'product': product});
    }
    if (lower == 'citas' ||
        lower == 'citas:' ||
        lower.startsWith('citas:') ||
        lower == 'agenda' ||
        lower == 'agenda:' ||
        lower.startsWith('agenda:')) {
      final date = _afterColon(text);
      return ToolCall(tool: 'calendar.available', args: {'date': date});
    }
    if (lower == 'memoria' ||
        lower == 'memoria:' ||
        lower.startsWith('memoria:')) {
      final q = _afterColon(text);
      return ToolCall(tool: 'memory.get', args: {'query': q});
    }
    if (lower.startsWith('recordar:')) {
      final rest = _afterColon(text);
      final eq = rest.indexOf('=');
      if (eq > 0 && eq < rest.length - 1) {
        return ToolCall(
          tool: 'memory.save',
          args: {
            'key': rest.substring(0, eq).trim(),
            'value': rest.substring(eq + 1).trim(),
          },
        );
      }
    }
    if (lower.startsWith('calcular:') || lower.startsWith('math:')) {
      final expr = _afterColon(text);
      if (expr.isNotEmpty) {
        return ToolCall(
          tool: 'math.evaluate',
          text: expr,
          args: {'expression': expr},
        );
      }
    }
    if (lower.startsWith('logica:')) {
      final expr = _afterColon(text);
      if (expr.isNotEmpty) {
        return ToolCall(
          tool: 'logic.evaluate',
          text: expr,
          args: {'expression': expr},
        );
      }
    }
    if (lower == 'mcp' || lower == 'mcp:' || lower.startsWith('mcp:')) {
      final q = _afterColon(text);
      return ToolCall(
        tool: 'mcp.read',
        text: q.isEmpty ? 'status' : q,
        args: {'action': q.isEmpty ? 'status' : q},
      );
    }
    return null;
  }

  static String _afterColon(String text) {
    final idx = text.indexOf(':');
    return idx < 0 ? '' : text.substring(idx + 1).trim();
  }
}
