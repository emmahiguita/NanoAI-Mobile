import '../../../../core/services/generative_inference_port.dart';
import '../../../../core/services/runtime_engine.dart';
import '../../data/media/document_data_analyzer.dart';
import '../intelligence/document_rag_search.dart';

/// Resultado de análisis o consulta IA contextualizada sobre el libro abierto.
final class BookAiAnalysisResult {
  const BookAiAnalysisResult({
    required this.body,
    required this.usedLlm,
    required this.providerLabel,
    required this.pagesCoveredLabel,
  });

  final String body;
  final bool usedLlm;
  final String providerLabel;
  final String pagesCoveredLabel;
}

/// Motor de análisis IA y RAG anti-spoilers para libros completos de Biblioteca.
///
/// **QUÉ HACE:**
/// Extrae bajo demanda el capítulo o rango de páginas alrededor de la lectura actual
/// (sin tope de 15 páginas ni recorte de 1800 caracteres) y ejecuta análisis estructural
/// + síntesis con el modelo local activo o proveedor cloud configurado.
///
/// **CÓMO FUNCIONA:**
/// Combina `DocumentDataAnalyzer` (métricas, términos clave y estructura) con
/// `DocumentRagSearch` acotado estrictamente hasta `currentPage` para responder preguntas
/// sin revelar páginas posteriores todavía no leídas.
///
/// **POR QUÉ EXISTE:**
/// Reemplaza el análisis truncado del visor anterior por estudio real de libros largos (< 170 líneas).
final class BookReaderAiAnalyzer {
  const BookReaderAiAnalyzer();

  static const int _maxPromptChars = 7500;
  static const int _spoilerChunkWindow = 18;

  /// Analiza o resume el tramo [fromPage]..[toPage] del libro usando texto real.
  Future<BookAiAnalysisResult> analyzeSection({
    required String bookTitle,
    required int fromPage,
    required int toPage,
    required Future<Map<int, String>> Function(int startPage, int endPage) loadRange,
    required RuntimeEngineNotifier? runtimeEngine,
    required bool engineIsLive,
  }) async {
    final pagesMap = await loadRange(fromPage, toPage);
    final entries = pagesMap.entries.where((e) => e.value.trim().isNotEmpty).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) {
      return BookAiAnalysisResult(
        body: 'No se encontró texto legible entre las páginas $fromPage y $toPage.',
        usedLlm: false,
        providerLabel: 'Extractor local',
        pagesCoveredLabel: 'Págs. $fromPage–$toPage',
      );
    }

    final joined = [
      for (final e in entries) '[Página ${e.key}]\n${e.value.trim()}',
    ].join('\n\n');
    final structural = DocumentDataAnalyzer.analyze(joined, documentName: bookTitle);
    final bounded = joined.length > _maxPromptChars
        ? '${joined.substring(0, _maxPromptChars)}...'
        : joined;
    final rangeLabel = entries.length == 1
        ? 'Pág. ${entries.first.key}'
        : 'Págs. ${entries.first.key}–${entries.last.key}';

    final llm = await _tryGenerate(
      runtimeEngine: runtimeEngine,
      engineIsLive: engineIsLive,
      prompt: 'Analiza el libro "$bookTitle" ($rangeLabel).\n'
          'Entrega en español claro:\n'
          '1) Resumen de las ideas principales\n'
          '2) Puntos clave y definiciones/cifras exactas presentes\n'
          '3) 2 preguntas de repaso.\n'
          'Usa solo el texto entregado, sin inventar.\n\n$bounded',
    );

    if (llm != null && llm.text.trim().isNotEmpty) {
      return BookAiAnalysisResult(
        body: llm.text.trim(),
        usedLlm: true,
        providerLabel: llm.provider,
        pagesCoveredLabel: rangeLabel,
      );
    }

    final structuralBody = [
      'Análisis estructural ($rangeLabel · ${joined.length} caracteres analizados):',
      structural.toPromptSummary(documentName: bookTitle),
      if (structural.numericInsights.isEmpty)
        'Consejo: carga un modelo local o proveedor API en Chat/Ajustes para generar síntesis narrativa e ideas clave con IA.',
    ].join('\n\n');

    return BookAiAnalysisResult(
      body: structuralBody,
      usedLlm: false,
      providerLabel: 'Análisis estructural local',
      pagesCoveredLabel: rangeLabel,
    );
  }

  /// Responde una pregunta buscando solo en páginas <= [currentPage] (guarda anti-spoiler).
  Future<BookAiAnalysisResult> askUpToCurrentPage({
    required String bookTitle,
    required String question,
    required int currentPage,
    required Future<Map<int, String>> Function(int startPage, int endPage) loadRange,
    required RuntimeEngineNotifier? runtimeEngine,
    required bool engineIsLive,
  }) async {
    final startScan = (currentPage - _spoilerChunkWindow + 1).clamp(1, currentPage);
    final pagesMap = await loadRange(startScan, currentPage);
    final ordered = pagesMap.entries.where((e) => e.value.trim().isNotEmpty).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (ordered.isEmpty) {
      return BookAiAnalysisResult(
        body: 'No hay texto extraído hasta la página $currentPage para responder.',
        usedLlm: false,
        providerLabel: 'RAG anti-spoiler',
        pagesCoveredLabel: 'Hasta pág. $currentPage',
      );
    }

    final corpus = [
      for (final e in ordered) '[Pág. ${e.key}]\n${e.value.trim()}',
    ].join('\n\n');
    final hits = const DocumentRagSearch().queryText(corpus, question, topK: 4);
    final evidence = hits.isEmpty
        ? corpus.substring(0, corpus.length.clamp(0, _maxPromptChars))
        : hits.map((h) => h.excerpt).join('\n\n---\n\n');

    final llm = await _tryGenerate(
      runtimeEngine: runtimeEngine,
      engineIsLive: engineIsLive,
      prompt: 'Responde en español basándote SOLO en estos fragmentos del libro "$bookTitle" '
          '(páginas $startScan–$currentPage, sin spoilers posteriores).\n'
          'Pregunta: $question\n\nFragmentos:\n$evidence',
    );

    if (llm != null && llm.text.trim().isNotEmpty) {
      return BookAiAnalysisResult(
        body: llm.text.trim(),
        usedLlm: true,
        providerLabel: '${llm.provider} (RAG ≤ pág. $currentPage)',
        pagesCoveredLabel: 'Págs. $startScan–$currentPage',
      );
    }

    final offlineEvidence = hits.isEmpty
        ? 'No hubo coincidencias exactas para "$question" entre las páginas $startScan y $currentPage.'
        : 'Coincidencias reales encontradas (págs. $startScan–$currentPage):\n\n'
            '${hits.map((h) => '• ${h.excerpt.trim()}').join('\n\n')}';

    return BookAiAnalysisResult(
      body: offlineEvidence,
      usedLlm: false,
      providerLabel: 'RAG BM25 local (≤ pág. $currentPage)',
      pagesCoveredLabel: 'Págs. $startScan–$currentPage',
    );
  }

  Future<({String text, String provider})?> _tryGenerate({
    required RuntimeEngineNotifier? runtimeEngine,
    required bool engineIsLive,
    required String prompt,
  }) async {
    if (engineIsLive && runtimeEngine != null) {
      final local = LocalLlamaInferenceAdapter(client: runtimeEngine.client);
      try {
        final reply = await local.generate(prompt: prompt, temperature: 0.25, maxTokens: 420);
        if (reply != null && reply.trim().isNotEmpty) {
          return (text: reply, provider: 'Modelo local');
        }
      } catch (_) {}
    }
    await CloudGenerativeInferenceAdapter.ensureLoaded();
    final cloud = CloudGenerativeInferenceAdapter();
    if (cloud.isConfigured) {
      try {
        final reply = await cloud.generate(prompt: prompt, temperature: 0.25, maxTokens: 420);
        if (reply != null && reply.trim().isNotEmpty) {
          return (text: reply, provider: cloud.providerId);
        }
      } catch (_) {}
    }
    return null;
  }
}
