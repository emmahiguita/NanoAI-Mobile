// browser_pc7_service.dart — Cliente real del Plugin PC7 (Context7 MCP) para Nano Browser.
//
// QUÉ HACE:
// Conecta el Inspector DevTools del navegador y el ecosistema de plugins de Nano con
// el servidor oficial MCP de Context7 (`https://mcp.context7.com/mcp`) usando JSON-RPC real.
//
// CÓMO FUNCIONA:
// Verifica primero `nanoPluginManagerProvider` (`pc7_context7`), reutiliza cualquier sesión
// activa en `mcpConnectionRegistryProvider` (`mcp.context7.remote`) o abre un `HttpMcpClient`
// Streamable HTTP acotado para invocar `resolve-library-id` y `query-docs`.
//
// POR QUÉ EXISTE:
// Permite consultar documentación técnica oficial y ejemplos actualizados de las librerías
// detectadas en vivo sobre la página web sin simulaciones (< 199 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../automation/engine/agent_dependencies.dart'
    show mcpConnectionRegistryProvider;
import '../../automation/engine/mcp/http_mcp_client.dart';
import '../../automation/engine/mcp/mcp_client_port.dart';
import 'nano_plugin_manager.dart';

class Pc7LibraryMatch {
  const Pc7LibraryMatch({
    required this.libraryId,
    required this.title,
    this.description = '',
  });

  final String libraryId;
  final String title;
  final String description;
}

class Pc7QueryOutcome {
  const Pc7QueryOutcome({
    required this.ok,
    required this.content,
    this.matches = const [],
    this.selectedLibraryId = '',
  });

  final bool ok;
  final String content;
  final List<Pc7LibraryMatch> matches;
  final String selectedLibraryId;
}

final browserPc7ServiceProvider = Provider<BrowserPc7Service>((ref) {
  final svc = BrowserPc7Service(ref);
  ref.onDispose(svc.dispose);
  return svc;
});

class BrowserPc7Service {
  static const String serverId = 'mcp.context7.remote';
  static const String defaultEndpoint = 'https://mcp.context7.com/mcp';

  final Ref _ref;
  HttpMcpClient? _ephemeralClient;

  BrowserPc7Service(this._ref);

  bool get isPluginEnabled => _ref
      .read(nanoPluginManagerProvider.notifier)
      .isToolEnabled('pc7.query_docs');

  Future<McpClientPort> _resolveClient() async {
    final registry = _ref.read(mcpConnectionRegistryProvider);
    final registered = registry.client(serverId);
    if (registered != null) return registered;
    return _ephemeralClient ??= HttpMcpClient(
      descriptor: const McpServerDescriptor(
        id: serverId,
        displayName: 'PC7 · Context7 Docs MCP',
        transport: McpTransportKind.streamableHttp,
        endpoint: defaultEndpoint,
      ),
      requestTimeout: const Duration(seconds: 15),
    );
  }

  /// Resuelve el identificador Context7 (`/org/project`) y consulta su documentación oficial.
  Future<Pc7QueryOutcome> searchAndQueryDocs({
    required String libraryOrId,
    required String query,
    String? language,
  }) async {
    if (!isPluginEnabled) {
      return const Pc7QueryOutcome(
        ok: false,
        content: 'El Plugin PC7 (Context7) está desactivado en el Centro de plugins.',
      );
    }
    final cleanLib = libraryOrId.trim();
    final cleanQuery = query.trim().isEmpty
        ? 'API overview, setup and common patterns'
        : query.trim();
    if (cleanLib.isEmpty) {
      return const Pc7QueryOutcome(
        ok: false,
        content: 'Indica una librería o selecciona una tecnología detectada en la página.',
      );
    }
    try {
      final client = await _resolveClient();
      var targetId = cleanLib.startsWith('/') ? cleanLib : '';
      var matches = const <Pc7LibraryMatch>[];

      if (targetId.isEmpty) {
        final res = await client.callTool(
          McpToolCall(
            serverId: serverId,
            toolName: 'resolve-library-id',
            arguments: {'libraryName': cleanLib, 'query': cleanQuery},
          ),
        );
        final rawText = res.content.map((c) => c.text ?? '').join('\n').trim();
        if (res.status != McpOperationStatus.success || rawText.isEmpty) {
          return Pc7QueryOutcome(
            ok: false,
            content: res.message ?? 'PC7 no devolvió coincidencias para "$cleanLib".',
          );
        }
        matches = _parseLibraryMatches(rawText);
        if (matches.isEmpty) {
          return Pc7QueryOutcome(ok: true, content: rawText);
        }
        targetId = matches.first.libraryId;
      }

      final docsRes = await client.callTool(
        McpToolCall(
          serverId: serverId,
          toolName: 'query-docs',
          arguments: {
            'libraryId': targetId,
            'query': cleanQuery,
            if (language != null && language.isNotEmpty) 'language': language,
          },
        ),
      );
      final docsText = docsRes.content.map((c) => c.text ?? '').join('\n').trim();
      if (docsRes.status != McpOperationStatus.success || docsText.isEmpty) {
        return Pc7QueryOutcome(
          ok: false,
          selectedLibraryId: targetId,
          matches: matches,
          content: docsRes.message ?? 'Sin fragmentos de documentación en PC7 para $targetId.',
        );
      }
      return Pc7QueryOutcome(
        ok: true,
        selectedLibraryId: targetId,
        matches: matches,
        content: docsText,
      );
    } catch (e) {
      return Pc7QueryOutcome(
        ok: false,
        content: 'Error de red consultando Plugin PC7 (Context7 MCP): $e',
      );
    }
  }

  List<Pc7LibraryMatch> _parseLibraryMatches(String raw) {
    final out = <Pc7LibraryMatch>[];
    final idRe = RegExp(r'Context7-compatible library ID:\s*(/[A-Za-z0-9_.\-/]+)');
    final titleRe = RegExp(r'-\s*Title:\s*(.+)');
    final descRe = RegExp(r'-\s*Description:\s*(.+)');
    for (final block in raw.split('----------')) {
      final idMatch = idRe.firstMatch(block);
      if (idMatch == null) continue;
      final id = idMatch.group(1)!.trim();
      final title = titleRe.firstMatch(block)?.group(1)?.trim() ?? id;
      final desc = descRe.firstMatch(block)?.group(1)?.trim() ?? '';
      out.add(Pc7LibraryMatch(libraryId: id, title: title, description: desc));
      if (out.length >= 6) break;
    }
    return out;
  }

  void dispose() {
    final client = _ephemeralClient;
    _ephemeralClient = null;
    if (client != null) client.disconnect();
  }
}
