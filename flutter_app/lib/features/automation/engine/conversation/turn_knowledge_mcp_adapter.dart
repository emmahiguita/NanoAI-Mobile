/// Adaptador MCP para descubrir e invocar herramientas de conocimiento/IA.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../mcp/mcp_client_port.dart';
import '../mcp/mcp_connection_registry.dart';
import 'turn_knowledge_fetcher.dart';
import 'turn_knowledge_router.dart';

final RegExp _camelBoundary = RegExp(r'([a-z0-9])([A-Z])');
final RegExp _wordToken = RegExp(r'[a-z0-9]+', caseSensitive: false);

const Set<String> _knowledgeMarkers = {
  'search',
  'query',
  'knowledge',
  'docs',
  'documentation',
  'wiki',
  'info',
  'information',
  'faq',
  'lookup',
  'retrieve',
  'retrieval',
  'rag',
};

const Set<String> _aiMarkers = {
  'ai',
  'llm',
  'model',
  'assistant',
  'deepseek',
  'chatgpt',
  'gemini',
  'claude',
  'kimi',
  'glm',
  'qwen',
};

const Set<String> _generationMarkers = {
  'chat',
  'ask',
  'answer',
  'generate',
  'generation',
  'inference',
  'completion',
  'prompt',
  'query',
  'respond',
  'response',
};

const Set<String> _queryFields = {
  'query',
  'prompt',
  'question',
  'search_query',
  'user_query',
  'user_prompt',
  'prompt_text',
  'q',
  'text',
  'input',
  'message',
  'user_message',
  'content',
  'instruction',
};

/// Extrae palabras normalizadas de servidor, nombre y descripción de una herramienta.
Set<String> _toolIdentityWords(McpRemoteTool tool) {
  final identity = '${tool.serverId} ${tool.name} ${tool.description}'
      .replaceAllMapped(
        _camelBoundary,
        (match) => '${match[1]} ${match[2]}',
      );
  return _wordToken
      .allMatches(identity)
      .map((match) => match.group(0)!.toLowerCase())
      .toSet();
}

/// Indica si una herramienta MCP corresponde a un asistente generativo de IA.
bool isMcpAiAssistantTool(McpRemoteTool tool) {
  final words = _toolIdentityWords(tool);
  return words.intersection(_aiMarkers).isNotEmpty &&
      words.intersection(_generationMarkers).isNotEmpty;
}

/// Construye argumentos compatibles con el `inputSchema` de [tool], o `null`.
Map<String, Object?>? buildMcpQueryArguments(
  McpRemoteTool tool,
  String query,
) {
  if (tool.annotations.destructiveHint) return null;
  final properties = tool.inputSchema['properties'];
  if (properties is! Map) return null;

  final arguments = <String, Object?>{};
  for (final entry in properties.entries) {
    if (entry.key is! String || entry.value is! Map) continue;
    final field = entry.key as String;
    if (!_queryFields.contains(field.toLowerCase())) continue;
    final type = (entry.value as Map)['type'];
    final acceptsString =
        type == 'string' || (type is List<dynamic> && type.contains('string'));
    if (acceptsString) arguments[field] = query;
  }
  if (arguments.isEmpty) return null;

  final required = tool.inputSchema['required'];
  if (required is List<dynamic> &&
      required.any(
        (field) => field is! String || !arguments.containsKey(field),
      )) {
    return null;
  }
  return arguments;
}

List<McpRemoteTool> _mcpAssistantCandidates(Iterable<McpRemoteTool> tools) =>
    tools
        .where((tool) {
          if (tool.annotations.destructiveHint) return false;
          final isAiGen = isMcpAiAssistantTool(tool);
          final isReadOnlyKnowledge =
              tool.annotations.readOnlyHint &&
              _toolIdentityWords(
                tool,
              ).intersection(_knowledgeMarkers).isNotEmpty;
          return (isAiGen || isReadOnlyKnowledge) &&
              buildMcpQueryArguments(tool, 'probe') != null;
        })
        .toList(growable: false);

/// Consulta la primera herramienta MCP compatible de lectura/IA con timeout acotado.
Future<ExternalKnowledgeResult?> queryMcpKnowledgeAssistant({
  required McpConnectionRegistry? registry,
  required McpKnowledgeToolCaller? caller,
  required String query,
  required String Function(String) promptBuilder,
}) async {
  if (registry == null || caller == null) return null;

  var candidates = _mcpAssistantCandidates(registry.lastTools.values);
  if (candidates.isEmpty && registry.servers.isNotEmpty) {
    try {
      final snapshot = await registry.refreshTools().timeout(
        const Duration(seconds: 6),
      );
      candidates = _mcpAssistantCandidates(snapshot.tools.values);
    } on Object catch (error) {
      debugPrint(
        '[knowledge-router] MCP discovery failed=${error.runtimeType}',
      );
    }
  }

  if (candidates.isEmpty) {
    debugPrint('[knowledge-router] no compatible MCP AI query tool');
    return null;
  }

  final tool = candidates.first;
  final payload = isMcpAiAssistantTool(tool) ? promptBuilder(query) : query;
  final arguments = buildMcpQueryArguments(tool, payload);
  if (arguments == null) return null;
  try {
    final answer = (await caller(
      tool,
      arguments,
    ).timeout(const Duration(seconds: 8)))?.trim();
    if (answer == null || answer.isEmpty) {
      debugPrint('[knowledge-router] MCP AI returned no text');
      return null;
    }
    debugPrint('[knowledge-router] HIT MCP: ${tool.qualifiedName}');
    return ExternalKnowledgeResult(
      query: query,
      rawKnowledge: answer,
      source: 'mcp_${tool.serverId}_${tool.name}',
    );
  } on Object catch (error) {
    debugPrint('[knowledge-router] MCP AI failed=${error.runtimeType}');
    return null;
  }
}
