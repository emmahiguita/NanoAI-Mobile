import '../language/linguistic_analyzer.dart';
import '../language/spanish_grammar_analyzer.dart';

/// Perfil lingüístico completo de un documento o texto extenso.
final class DocumentLinguisticProfile {
  final int paragraphCount;
  final int sentenceCount;
  final int wordCount;
  final int uniqueWordCount;
  final String dominantTense;
  final String dominantPerson;
  final int negationCount;
  final List<String> detectedIntents;
  final List<String> extractedEntities;
  final String registerTone;
  final String detectedLanguage;

  const DocumentLinguisticProfile({
    required this.paragraphCount,
    required this.sentenceCount,
    required this.wordCount,
    required this.uniqueWordCount,
    required this.dominantTense,
    required this.dominantPerson,
    required this.negationCount,
    required this.detectedIntents,
    required this.extractedEntities,
    required this.registerTone,
    this.detectedLanguage = 'es',
  });

  String toSummaryBlock() {
    final lexicalRichness = wordCount == 0
        ? 0
        : ((uniqueWordCount / wordCount) * 100).round();
    return 'Perfil lingüístico [$detectedLanguage]: $paragraphCount párrafos, $sentenceCount oraciones, '
        '$wordCount palabras ($uniqueWordCount únicas, riqueza léxica $lexicalRichness%). '
        'Registro: $registerTone. Tiempo dominante: $dominantTense ($dominantPerson). '
        'Negaciones detectadas: $negationCount.'
        '${detectedIntents.isNotEmpty ? ' Intenciones: ${detectedIntents.join(", ")}.' : ''}'
        '${extractedEntities.isNotEmpty ? ' Entidades/datos: ${extractedEntities.take(8).join(", ")}.' : ''}';
  }
}

/// Analizador lingüístico documental que conecta [LinguisticAnalyzer] y
/// [SpanishGrammarAnalyzer] sobre párrafos y oraciones completas.
final class DocumentLinguisticProfiler {
  const DocumentLinguisticProfiler();

  static const _linguistic = LinguisticAnalyzer();
  static final _dateRegex = RegExp(
    r'\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b|\b\d{4}-\d{2}-\d{2}\b',
  );
  static final _percentRegex = RegExp(r'\b\d+(?:[.,]\d+)?%');
  static final _emailOrUrlRegex = RegExp(
    r'https?://[^\s]+|[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

  DocumentLinguisticProfile profile(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const DocumentLinguisticProfile(
        paragraphCount: 0,
        sentenceCount: 0,
        wordCount: 0,
        uniqueWordCount: 0,
        dominantTense: 'indeterminado',
        dominantPerson: 'indeterminada',
        negationCount: 0,
        detectedIntents: [],
        extractedEntities: [],
        registerTone: 'neutro',
      );
    }

    final paragraphs = trimmed
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final sentences = trimmed
        .split(RegExp(r'[.!?\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final words = trimmed
        .toLowerCase()
        .split(RegExp(r'[^a-záéíóúñ0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();

    final tenseVotes = <String, int>{};
    final personVotes = <String, int>{};
    final intents = <String>{};
    var negations = 0;

    for (final sentence in sentences.take(120)) {
      final signals = _linguistic.analyze(sentence);
      if (signals.hasNegation) negations++;
      intents.addAll(signals.detectedIntents);
      final grammar = SpanishGrammarAnalyzer.analyze(sentence);
      if (grammar.tense != 'indeterminado') {
        tenseVotes[grammar.tense] = (tenseVotes[grammar.tense] ?? 0) + 1;
      }
      if (grammar.grammaticalPerson != 'indeterminada') {
        personVotes[grammar.grammaticalPerson] =
            (personVotes[grammar.grammaticalPerson] ?? 0) + 1;
      }
    }

    final entities = <String>{
      ..._dateRegex.allMatches(trimmed).map((m) => m.group(0)!),
      ..._percentRegex.allMatches(trimmed).map((m) => m.group(0)!),
      ..._emailOrUrlRegex.allMatches(trimmed).map((m) => m.group(0)!),
    }.take(12).toList();

    return DocumentLinguisticProfile(
      paragraphCount: paragraphs.length,
      sentenceCount: sentences.length,
      wordCount: words.length,
      uniqueWordCount: words.toSet().length,
      dominantTense: _topKey(tenseVotes) ?? 'indeterminado',
      dominantPerson: _topKey(personVotes) ?? 'indeterminada',
      negationCount: negations,
      detectedIntents: intents.toList(),
      extractedEntities: entities,
      registerTone: _inferTone(trimmed),
      detectedLanguage: _detectLanguage(words),
    );
  }

  static String _detectLanguage(List<String> words) {
    if (words.isEmpty) return 'es';
    final set = words.toSet();
    final scores = <String, int>{
      'es': const {'el', 'la', 'los', 'las', 'de', 'que', 'para', 'con', 'por'}.intersection(set).length,
      'en': const {'the', 'and', 'for', 'with', 'that', 'this', 'from', 'are'}.intersection(set).length,
      'pt': const {'não', 'para', 'com', 'uma', 'dos', 'das', 'que', 'são'}.intersection(set).length,
      'fr': const {'les', 'des', 'une', 'pour', 'avec', 'dans', 'est', 'sont'}.intersection(set).length,
    };
    return _topKey(scores) ?? 'es';
  }

  static String? _topKey(Map<String, int> counts) {
    if (counts.isEmpty) return null;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  static String _inferTone(String text) {
    final lower = text.toLowerCase();
    if (RegExp(r'\b(cláusula|contrato|deberá|obligatorio|artículo|ley)\b')
        .hasMatch(lower)) {
      return 'normativo / legal';
    }
    if (RegExp(r'\b(factura|subtotal|iva|cotización|precio|saldo)\b')
        .hasMatch(lower)) {
      return 'comercial / financiero';
    }
    if (RegExp(r'\b(metodología|hipótesis|conclusión|resultado|teorema)\b')
        .hasMatch(lower)) {
      return 'técnico / académico';
    }
    return 'informativo / general';
  }
}
