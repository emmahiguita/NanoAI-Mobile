import '../../business/business_document_library.dart';
import '../../intelligence/document_draft_composer.dart';
import '../../intelligence/document_intelligence_engine.dart';
import '../../intelligence/document_library_rag.dart';
import '../../intelligence/document_rag_search.dart';
import '../../intelligence/logic_reasoning_engine.dart';
import '../../intelligence/math_expression_evaluator.dart';
import '../tool_call.dart';

/// Ejecutor de herramientas de Inteligencia Documental, Redacción, Lógica y Matemática.
final class DocumentIntelligenceToolHandler {
  DocumentIntelligenceToolHandler({
    DocumentIntelligenceEngine? engine,
    DocumentDraftComposer? composer,
    MathExpressionEvaluator? mathEvaluator,
    LogicReasoningEngine? logicEngine,
  }) : _engine = engine ?? DocumentIntelligenceEngine(),
       _composer = composer ?? const DocumentDraftComposer(),
       _math = mathEvaluator ?? const MathExpressionEvaluator(),
       _logic = logicEngine ?? const LogicReasoningEngine();

  final DocumentIntelligenceEngine _engine;
  final DocumentDraftComposer _composer;
  final MathExpressionEvaluator _math;
  final LogicReasoningEngine _logic;
  static const _rag = DocumentRagSearch();

  Future<String> execute(ToolCall call) async => switch (call.tool) {
    'doc.analyze' => analyzeDocument(call),
    'doc.summarize' => summarizeDocument(call),
    'doc.draft' => draftDocument(call),
    'doc.query' => queryDocument(call),
    'doc.library_query' => queryLibrary(call),
    'doc.compare' => compareDocuments(call),
    'math.evaluate' => evaluateMath(call),
    'logic.evaluate' => evaluateLogic(call),
    _ => '[doc] Herramienta no soportada: ${call.tool}',
  };

  Future<String> analyzeDocument(ToolCall call) async {
    final path = (call.args?['path'] as String?)?.trim();
    final text = (call.textArg ?? call.args?['content'] as String?)?.trim();
    if (path != null && path.isNotEmpty) {
      final report = await _engine.analyzeFile(path);
      return report.toStructuredOutput();
    }
    if (text != null && text.isNotEmpty) {
      final name = (call.args?['title'] as String?)?.trim() ?? 'Texto';
      final report = _engine.analyzeText(text, sourceName: name);
      return report.toStructuredOutput();
    }
    return '[doc.analyze] Indica "path" de un archivo o "text" para analizar.';
  }

  Future<String> summarizeDocument(ToolCall call) async {
    final path = (call.args?['path'] as String?)?.trim();
    final text = (call.textArg ?? call.args?['content'] as String?)?.trim();
    final maxSentences = (call.args?['maxSentences'] as num?)?.toInt() ?? 5;
    if (path != null && path.isNotEmpty) {
      final report = await _engine.analyzeFile(path);
      return 'Resumen de ${report.sourceName}:\n- ${report.executiveSummary}';
    }
    if (text != null && text.isNotEmpty) {
      return 'Resumen:\n- ${_engine.summarizeText(text, maxSentences: maxSentences)}';
    }
    return '[doc.summarize] Indica "path" o "text" para resumir.';
  }

  Future<String> draftDocument(ToolCall call) async {
    final path = (call.args?['path'] as String?)?.trim();
    final text = (call.textArg ?? call.args?['content'] as String?)?.trim();
    final title = (call.args?['title'] as String?)?.trim() ?? 'Borrador';
    final style = DocumentDraftComposer.parseStyle(
      call.args?['style'] as String?,
    );
    final instruction = (call.args?['instruction'] as String?)?.trim();
    final savePdf = call.args?['savePdf'] == true;

    DocumentIntelligenceReport report;
    if (path != null && path.isNotEmpty) {
      report = await _engine.analyzeFile(path);
    } else if (text != null && text.isNotEmpty) {
      report = _engine.analyzeText(text, sourceName: title);
    } else {
      return '[doc.draft] Indica "path" o "text" base para redactar.';
    }

    final draft = _composer.composeFromReport(
      report,
      style: style,
      customInstruction: instruction,
    );
    if (!savePdf) return draft;

    final file = await _composer.exportDraftToPdf(
      title: title,
      body: draft,
      business: (call.args?['business'] as String?)?.trim() ?? 'General',
      category: (call.args?['category'] as String?)?.trim() ?? 'Reportes',
    );
    return '$draft\n\n[PDF guardado en]: ${file.path}';
  }

  String evaluateMath(ToolCall call) {
    final expr = (call.textArg ?? call.args?['expression'] as String?)?.trim() ?? '';
    if (expr.isEmpty) {
      return '[math.evaluate] Indica una expresión, porcentaje o ecuación lineal.';
    }
    final res = _math.evaluate(expr);
    if (!res.ok) return '[math.evaluate] ${res.formatted}';
    return res.detail.isNotEmpty ? res.detail : '${res.input} = ${res.formatted}';
  }

  String evaluateLogic(ToolCall call) {
    final mode = (call.args?['mode'] as String?)?.trim().toLowerCase() ?? 'auto';
    final input = (call.textArg ?? call.args?['formula'] as String?)?.trim() ?? '';
    if (input.isEmpty) {
      return '[logic.evaluate] Indica una fórmula proposicional o texto a verificar.';
    }
    final looksLikeFormula =
        mode == 'formula' ||
        RegExp(r'\b(AND|OR|NOT|IMPLIES|XOR|IFF)\b|->|=>|<->|&&|\|\|').hasMatch(input);
    if (looksLikeFormula) {
      final rawBindings = call.args?['bindings'];
      final bindings = <String, bool>{};
      if (rawBindings is Map) {
        for (final entry in rawBindings.entries) {
          bindings['${entry.key}'] = entry.value == true;
        }
      }
      final res = _logic.evaluateFormula(input, bindings: bindings);
      if (res.truthTableRows.isEmpty) return res.summary;
      return '${res.summary}\n${res.truthTableRows.join('\n')}';
    }
    final res = _logic.analyzeText(input);
    final buf = StringBuffer(res.summary);
    for (final r in res.rulesDetected) {
      buf.write('\n- $r');
    }
    for (final c in res.contradictions) {
      buf.write('\n[CONTRADICCIÓN] $c');
    }
    return buf.toString();
  }

  Future<String> queryDocument(ToolCall call) async {
    final path = (call.args?['path'] as String?)?.trim();
    final content = (call.args?['content'] as String?)?.trim();
    final query = (call.textArg ?? call.args?['query'] as String?)?.trim() ?? '';
    if (query.isEmpty) return '[doc.query] Indica "query" o texto de consulta.';
    final rawText = (path != null && path.isNotEmpty)
        ? (await _engine.analyzeFile(path)).rawText
        : (content ?? '');
    if (rawText.isEmpty) return '[doc.query] Indica "path" o "content" para consultar.';
    final matches = _rag.queryText(rawText, query);
    if (matches.isEmpty) return '[doc.query] Sin fragmentos relevantes para "$query".';
    return matches
        .map((m) => '[Fragmento ${m.chunkIndex} · score=${m.score.toStringAsFixed(1)}]\n${m.excerpt}')
        .join('\n\n');
  }

  Future<String> compareDocuments(ToolCall call) async {
    final pathA = (call.args?['pathA'] as String?)?.trim() ?? '';
    final pathB = (call.args?['pathB'] as String?)?.trim() ?? '';
    if (pathA.isEmpty || pathB.isEmpty) {
      return '[doc.compare] Indica "pathA" y "pathB" para comparar dos documentos.';
    }
    final repA = await _engine.analyzeFile(pathA);
    final repB = await _engine.analyzeFile(pathB);
    return _rag.compareReports(repA, repB);
  }

  Future<String> queryLibrary(ToolCall call) async {
    final query = (call.textArg ?? call.args?['query'] as String?)?.trim() ?? '';
    if (query.isEmpty) return '[doc.library_query] Indica "query" o texto de búsqueda.';
    final business = (call.args?['business'] as String?)?.trim() ?? 'General';
    final category = (call.args?['category'] as String?)?.trim() ?? BusinessDocumentLibrary.allCategory;
    final hits = await DocumentLibraryRag(engine: _engine).queryLibrary(
      query: query,
      business: business,
      category: category,
    );
    if (hits.isEmpty) return '[doc.library_query] Sin coincidencias en la biblioteca "$business".';
    return hits
        .map((h) => '[${h.fileName} · score=${h.match.score.toStringAsFixed(1)}]\n${h.match.excerpt}')
        .join('\n\n');
  }
}
