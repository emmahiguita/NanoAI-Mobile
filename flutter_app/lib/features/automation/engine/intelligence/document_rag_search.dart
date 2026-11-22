import 'document_intelligence_engine.dart';

/// Fragmento recuperado de un documento con su puntaje de relevancia.
final class DocumentChunkMatch {
  final int chunkIndex;
  final String excerpt;
  final double score;

  const DocumentChunkMatch({
    required this.chunkIndex,
    required this.excerpt,
    required this.score,
  });
}

/// Motor local de búsqueda semántica por fragmentos (RAG ligero) y comparación
/// estructural/lógica/numérica entre dos documentos.
final class DocumentRagSearch {
  const DocumentRagSearch();

  /// Divide [text] en fragmentos y devuelve los [topK] más relevantes para [query].
  List<DocumentChunkMatch> queryText(
    String text,
    String query, {
    int topK = 4,
    int chunkSize = 600,
  }) {
    final cleanText = text.trim();
    final cleanQuery = query.trim();
    if (cleanText.isEmpty || cleanQuery.isEmpty) return const [];

    final queryTokens = _tokenize(cleanQuery);
    if (queryTokens.isEmpty) return const [];
    final queryLower = cleanQuery.toLowerCase();

    final chunks = _chunkText(cleanText, chunkSize: chunkSize);
    final matches = <DocumentChunkMatch>[];

    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final lower = chunk.toLowerCase();
      final chunkTokens = _tokenize(chunk);
      if (chunkTokens.isEmpty) continue;

      var score = 0.0;
      for (final qt in queryTokens) {
        final hits = chunkTokens.where((ct) => ct == qt || ct.contains(qt)).length;
        if (hits > 0) score += 1.0 + (hits - 1) * 0.35;
      }
      if (lower.contains(queryLower)) score += 3.0;
      if (score > 0) {
        matches.add(DocumentChunkMatch(chunkIndex: i + 1, excerpt: chunk, score: score));
      }
    }

    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.take(topK).toList();
  }

  /// Compara dos reportes documentales en métricas, cifras, lógica y vocabulario.
  String compareReports(
    DocumentIntelligenceReport a,
    DocumentIntelligenceReport b,
  ) {
    final buf = StringBuffer()
      ..writeln('=== COMPARACIÓN DOCUMENTAL: "${a.sourceName}" vs "${b.sourceName}" ===')
      ..writeln(
        'Extensión: ${a.linguisticProfile.wordCount} palabras (${a.linguisticProfile.registerTone}) '
        'vs ${b.linguisticProfile.wordCount} palabras (${b.linguisticProfile.registerTone}).',
      )
      ..writeln(
        'Reglas lógicas: ${a.logicAnalysis.rulesDetected.length} vs ${b.logicAnalysis.rulesDetected.length}. '
        'Contradicciones: ${a.logicAnalysis.contradictions.length} vs ${b.logicAnalysis.contradictions.length}.',
      );

    final finA = a.dataAnalysis.financialHighlights.toSet();
    final finB = b.dataAnalysis.financialHighlights.toSet();
    final onlyA = finA.difference(finB).take(4);
    final onlyB = finB.difference(finA).take(4);
    if (onlyA.isNotEmpty) {
      buf.writeln('\nCifras solo en ${a.sourceName}: ${onlyA.join(' | ')}');
    }
    if (onlyB.isNotEmpty) {
      buf.writeln('Cifras solo en ${b.sourceName}: ${onlyB.join(' | ')}');
    }

    final rulesA = a.logicAnalysis.rulesDetected.toSet();
    final rulesB = b.logicAnalysis.rulesDetected.toSet();
    final diffRulesA = rulesA.difference(rulesB).take(4);
    final diffRulesB = rulesB.difference(rulesA).take(4);
    if (diffRulesA.isNotEmpty) {
      buf.writeln('\nReglas exclusivas de ${a.sourceName}:');
      for (final r in diffRulesA) {
        buf.writeln('  - $r');
      }
    }
    if (diffRulesB.isNotEmpty) {
      buf.writeln('Reglas exclusivas de ${b.sourceName}:');
      for (final r in diffRulesB) {
        buf.writeln('  - $r');
      }
    }
    return buf.toString().trim();
  }

  static List<String> _chunkText(String text, {required int chunkSize}) {
    final paragraphs = text.split(RegExp(r'\n\s*\n'));
    final chunks = <String>[];
    final current = StringBuffer();
    for (final p in paragraphs) {
      final trimmed = p.trim();
      if (trimmed.isEmpty) continue;
      if (current.length + trimmed.length > chunkSize && current.isNotEmpty) {
        chunks.add(current.toString().trim());
        current.clear();
      }
      if (trimmed.length > chunkSize) {
        for (var i = 0; i < trimmed.length; i += chunkSize) {
          final end = (i + chunkSize < trimmed.length) ? i + chunkSize : trimmed.length;
          chunks.add(trimmed.substring(i, end));
        }
      } else {
        if (current.isNotEmpty) current.writeln();
        current.write(trimmed);
      }
    }
    if (current.isNotEmpty) chunks.add(current.toString().trim());
    return chunks;
  }

  static List<String> _tokenize(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^a-záéíóúñ0-9]+'))
      .where((w) => w.length >= 3)
      .toList();
}
