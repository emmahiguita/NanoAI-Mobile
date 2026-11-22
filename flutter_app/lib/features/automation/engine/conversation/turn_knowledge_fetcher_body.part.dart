part of 'turn_knowledge_fetcher.dart';

// QUÉ HACE: Orquesta la cascada de proveedores externos para responder consultas.
// CÓMO FUNCIONA: Intenta MCP → BrowserAiGateway → ReverseAgent → WebKnowledgeService.
// POR QUÉ: Desacopla la secuencia de fallback del filtro web y del adaptador MCP.
/// Ejecutor de cascada para búsqueda de conocimiento e IA externa.
final class TurnKnowledgeFetcher {
  final BrowserAiGateway? _browserAiGateway;
  final McpConnectionRegistry? _mcpRegistry;
  final McpKnowledgeToolCaller? _mcpKnowledgeToolCaller;
  final WebKnowledgeService _webService;
  final ReverseAgentClient _reverseClient;

  const TurnKnowledgeFetcher({
    BrowserAiGateway? browserAiGateway,
    McpConnectionRegistry? mcpConnectionRegistry,
    McpKnowledgeToolCaller? mcpKnowledgeToolCaller,
    WebKnowledgeService webKnowledgeService = const WebKnowledgeService(),
    ReverseAgentClient reverseAgentClient = const ReverseAgentClient(),
  }) : _browserAiGateway = browserAiGateway,
       _mcpRegistry = mcpConnectionRegistry,
       _mcpKnowledgeToolCaller = mcpKnowledgeToolCaller,
       _webService = webKnowledgeService,
       _reverseClient = reverseAgentClient;

  /// Ejecuta la cascada completa de proveedores externos.
  Future<ExternalKnowledgeResult> executeCascade(String sanitized) async {
    final providerId = _detectPreferredProvider(sanitized);
    debugPrint(
      '[knowledge-router] start provider=$providerId queryChars=${sanitized.length}',
    );

    if (providerId == 'auto') {
      final mcpResult = await _queryMcp(sanitized);
      if (mcpResult != null) return mcpResult;
    }

    final browserAiResult = await _queryBrowserAi(sanitized, providerId);
    if (browserAiResult != null) return browserAiResult;

    if (providerId != 'auto') {
      final mcpResult = await _queryMcp(sanitized);
      if (mcpResult != null) return mcpResult;
    }

    final reverseResult = await _queryReverseAgent(sanitized);
    if (reverseResult != null) return reverseResult;

    final webResult = await _queryWebKnowledge(sanitized);
    if (webResult != null) return webResult;

    debugPrint('[knowledge-router] no source returned usable content');
    return ExternalKnowledgeResult.empty;
  }

  String _detectPreferredProvider(String sanitized) {
    final lower = sanitized.toLowerCase();
    if (lower.contains('deepseek')) return 'deepseek';
    if (lower.contains('chatgpt') || lower.contains('openai')) return 'chatgpt';
    if (lower.contains('gemini')) return 'gemini';
    return 'auto';
  }

  Future<ExternalKnowledgeResult?> _queryMcp(String query) =>
      queryMcpKnowledgeAssistant(
        registry: _mcpRegistry,
        caller: _mcpKnowledgeToolCaller,
        query: query,
        promptBuilder: _assistantPrompt,
      );

  Future<ExternalKnowledgeResult?> _queryBrowserAi(
    String sanitized,
    String providerId,
  ) async {
    final gateway = _browserAiGateway;
    if (gateway == null) return null;
    try {
      final aiRes = await gateway
          .query(
            BrowserAiQuery(
              providerId: providerId,
              prompt: _assistantPrompt(sanitized),
              timeout: const Duration(seconds: 18),
            ),
          )
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () => BrowserAiResponse.failure(
              providerId: providerId,
              error: 'Tiempo de respuesta agotado.',
              status: BrowserAiResponseStatus.timeout,
            ),
          );
      if (aiRes.isCompleted && aiRes.content.trim().isNotEmpty) {
        debugPrint(
          '[knowledge-router] HIT BrowserAiGateway: ${aiRes.providerId}',
        );
        return ExternalKnowledgeResult(
          query: sanitized,
          rawKnowledge: aiRes.content.trim(),
          source: 'browser_ai_${aiRes.providerId}',
        );
      }
      debugPrint(
        '[knowledge-router] BrowserAiGateway status=${aiRes.status.name}; '
        'continúa fallback',
      );
    } on Object catch (e) {
      debugPrint('[knowledge-router] browser_ai error=${e.runtimeType}');
    }
    return null;
  }

  Future<ExternalKnowledgeResult?> _queryReverseAgent(String sanitized) async {
    try {
      final bridgeHealthy = await _reverseClient.checkHealth().timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
      if (!bridgeHealthy) return null;
      final res = await _reverseClient
          .query(
            provider: 'chatgpt',
            prompt: _assistantPrompt(sanitized),
            timeout: const Duration(seconds: 8),
          )
          .timeout(const Duration(seconds: 9));
      if (res.ok && res.response.trim().isNotEmpty) {
        debugPrint(
          '[knowledge-router] HIT ReverseAgent: ${res.actualProvider}',
        );
        return ExternalKnowledgeResult(
          query: sanitized,
          rawKnowledge: res.response.trim(),
          source: res.actualProvider,
        );
      }
    } on Object catch (error) {
      debugPrint(
        '[knowledge-router] reverse-agent failed=${error.runtimeType}',
      );
    }
    return null;
  }

  Future<ExternalKnowledgeResult?> _queryWebKnowledge(String sanitized) =>
      queryWebKnowledgeFallback(
        webService: _webService,
        sanitizedQuery: sanitized,
      );

  static String _assistantPrompt(String query) =>
      'Eres el asistente personal de Nano. Responde directamente en español '
      'natural, profesional y con gramática cuidada. Contesta la consulta actual '
      'con claridad; conserva los hechos y la intención. No menciones modelos, '
      'herramientas ni que consultaste una fuente. No inventes datos personales '
      'ni hechos que no conozcas; si la pregunta es ambigua, pide una aclaración.\n\n'
      'Mensaje: $query';

  Future<void> dispose() async {
    try {
      await _reverseClient.stopBridge();
    } on Object catch (_) {}
  }
}
