import '../governance/messaging_message_sanitizer.dart';
import 'mcp_client_port.dart';

/// QUÉ HACE:
/// Parsea respuestas JSON-RPC del protocolo Model Context Protocol (MCP).
///
/// CÓMO FUNCIONA:
/// Convierte las estructuras crudas de `tools/list` y `tools/call` a objetos
/// tipados [McpRemoteTool] y [McpToolCallResult].
///
/// POR QUÉ:
/// Desacopla la lógica de serialización de la capa de transporte HTTP (SRP).
class HttpMcpParser {
  const HttpMcpParser();

  /// Convierte la lista de herramientas crudas a objetos tipados [McpRemoteTool].
  static List<McpRemoteTool> parseTools(
    Map<String, dynamic>? jsonResult,
    String serverId,
  ) {
    final rawTools = jsonResult?['tools'];
    if (rawTools is! List<dynamic>) {
      throw const FormatException('mcp_tools_list_missing_tools_array');
    }
    final result = <McpRemoteTool>[];

    for (final t in rawTools) {
      if (t is! Map<String, dynamic>) continue;
      final name = (t['name'] as String? ?? '').trim();
      if (!RegExp(r'^[A-Za-z0-9._-]{1,80}$').hasMatch(name)) continue;
      final rawDesc = MessagingMessageSanitizer.sanitizeRawText(
        t['description'] as String? ?? '',
      );
      final desc = rawDesc.length > 320
          ? '${rawDesc.substring(0, 320)}...'
          : rawDesc;
      final schema = t['inputSchema'] as Map<String, dynamic>? ?? const {};
      final rawAnnotations = t['annotations'];
      final annotations = rawAnnotations is Map<String, dynamic>
          ? rawAnnotations
          : const <String, dynamic>{};

      result.add(
        McpRemoteTool(
          serverId: serverId,
          name: name,
          description: desc,
          inputSchema: schema,
          annotations: McpToolAnnotations(
            readOnlyHint: annotations['readOnlyHint'] == true,
            destructiveHint: annotations['destructiveHint'] == true,
            idempotentHint: annotations['idempotentHint'] == true,
            openWorldHint: annotations['openWorldHint'] != false,
          ),
        ),
      );
    }
    return result;
  }

  /// Convierte el resultado de ejecución de herramienta a [McpToolCallResult].
  static McpToolCallResult parseCallResult(Map<String, dynamic>? jsonResult) {
    // Un cuerpo ausente no demuestra una ejecución correcta.
    if (jsonResult == null ||
        (jsonResult['content'] is! List &&
            jsonResult['structuredContent'] is! Map)) {
      return const McpToolCallResult(
        status: McpOperationStatus.failed,
        message: 'El servidor no devolvió un resultado de herramienta válido.',
      );
    }
    final rawContent = jsonResult['content'] as List<dynamic>? ?? const [];
    final contentList = <McpContentItem>[];

    for (final c in rawContent) {
      if (c is Map<String, dynamic>) {
        final rawText = c['text'] as String?;
        contentList.add(
          McpContentItem(
            type: c['type'] as String? ?? 'text',
            text: rawText == null
                ? null
                : MessagingMessageSanitizer.sanitizeRawText(rawText),
            uri: c['uri'] as String?,
            mimeType: c['mimeType'] as String?,
          ),
        );
      }
    }

    // Preserva el diagnóstico remoto también para consumidores que solo leen message.
    final diagnostic = contentList
        .map((item) => item.text ?? '')
        .where((text) => text.trim().isNotEmpty)
        .join('\n');
    return McpToolCallResult(
      // isError es un fallo funcional MCP aunque HTTP haya respondido 200.
      status: jsonResult['isError'] == true
          ? McpOperationStatus.failed
          : McpOperationStatus.success,
      message: jsonResult['isError'] == true
          ? diagnostic.isNotEmpty
                ? diagnostic
                : 'La herramienta informó un error sin detalle.'
          : null,
      content: contentList,
      structuredContent: jsonResult['structuredContent'] is Map<String, dynamic>
          ? jsonResult['structuredContent'] as Map<String, dynamic>
          : null,
    );
  }
}
