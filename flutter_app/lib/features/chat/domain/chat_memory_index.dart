import '../../../core/models/chat_models.dart';

/// Retrieves relevant messages from Chat's persisted transcript.
class ChatMemoryIndex {
  const ChatMemoryIndex();

  static const _stopWords = <String>{
    'que',
    'como',
    'cuando',
    'donde',
    'cual',
    'quien',
    'por',
    'para',
    'sobre',
    'acerca',
    'dije',
    'dijiste',
    'dijimos',
    'recuerdo',
    'recuerdas',
    'recordar',
    'recuerda',
    'acuerdas',
    'acuerdo',
    'hablamos',
    'conversamos',
    'chat',
    'historial',
    'conversacion',
    'antes',
    'esto',
    'eso',
    'aquello',
    'algo',
    'una',
    'uno',
    'unas',
    'unos',
    'las',
    'los',
    'del',
    'con',
    'sin',
    'mi',
    'mis',
    'me',
    'te',
    'tu',
    'tus',
    'yo',
    'era',
    'fue',
    'son',
    'estaba',
    'este',
    'esta',
    'estos',
    'estas',
    'mas',
  };

  /// Searches the full Chat transcript with IDF weighting, prefix fallback,
  /// speaker priority, and recency bias. A blank query returns the newest
  /// messages, optionally limited to one speaker.
  List<ChatMessage> search(
    List<ChatMessage> history,
    String query, {
    int limit = 3,
    MessageSender? speaker,
  }) {
    final terms = _keywords(normalizeText(query)).toSet().toList();
    final eligible = <({int index, ChatMessage message, List<String> tokens})>[];
    final docFreq = <String, int>{};

    for (var i = 0; i < history.length; i++) {
      final message = history[i];
      if (message.status == MessageStatus.error ||
          message.text.trim().isEmpty ||
          (speaker != null && message.sender != speaker)) {
        continue;
      }
      final tokens = _keywords(normalizeText(message.text));
      eligible.add((index: i, message: message, tokens: tokens));
      if (terms.isEmpty) continue;
      final unique = tokens.toSet();
      for (final term in terms) {
        if (_hasTermMatch(unique, term) > 0) {
          docFreq[term] = (docFreq[term] ?? 0) + 1;
        }
      }
    }

    final totalDocs = eligible.length;
    final candidates = <({ChatMessage message, double score, int index})>[];
    for (final entry in eligible) {
      var score = 0.0;
      if (terms.isNotEmpty) {
        final unique = entry.tokens.toSet();
        var termScore = 0.0;
        var matchedTerms = 0;
        for (final term in terms) {
          final matchWeight = _hasTermMatch(unique, term);
          if (matchWeight <= 0) continue;
          matchedTerms++;
          final df = docFreq[term] ?? 1;
          // Peso IDF suavizado para priorizar términos raros/específicos.
          final idf = 1.0 + (totalDocs - df + 0.5) / (df + 0.5);
          termScore += matchWeight * idf;
        }
        if (matchedTerms == 0) continue;
        score += termScore * 100.0 / terms.length;
      }
      if (entry.message.sender == MessageSender.user) score += 15.0;
      // Bono acotado de recencia para desempatar a favor de turnos recientes.
      if (history.isNotEmpty) score += (entry.index / history.length) * 10.0;
      candidates.add((message: entry.message, score: score, index: entry.index));
    }

    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : b.index.compareTo(a.index);
    });
    return candidates.take(limit).map((item) => item.message).toList();
  }

  /// Retorna 1.0 en coincidencia exacta o 0.65 por prefijo (términos >= 4 chars).
  double _hasTermMatch(Set<String> uniqueTokens, String term) {
    if (uniqueTokens.contains(term)) return 1.0;
    if (term.length < 4) return 0.0;
    for (final token in uniqueTokens) {
      if (token.length >= 4 &&
          (token.startsWith(term) || term.startsWith(token))) {
        return 0.65;
      }
    }
    return 0.0;
  }

  /// Adds a few relevant, verbatim past turns, including turns outside the
  /// model's recent prompt window.
  String contextFor(List<ChatMessage> history, String currentText) {
    final query = normalizeText(currentText);
    if (_keywords(query).isEmpty || history.isEmpty) return '';
    final matches = search(history, query);
    if (matches.isEmpty) return '';
    return matches
        .map((message) {
          final speaker = message.sender == MessageSender.user
              ? 'Usuario'
              : 'Nano';
          return '$speaker dijo: «${_clip(message.text.trim(), 240)}»';
        })
        .join('\n');
  }

  static String normalizeText(String value) => value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  List<String> _keywords(String text) => text
      .split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.length > 2 && !_stopWords.contains(word))
      .map(_singularize)
      .toList();

  String _singularize(String word) {
    if (word.length > 5 && word.endsWith('es')) {
      return word.substring(0, word.length - 2);
    }
    if (word.length > 4 && word.endsWith('s')) {
      return word.substring(0, word.length - 1);
    }
    return word;
  }

  String _clip(String value, int maxChars) => value.length <= maxChars
      ? value
      : '${value.substring(0, maxChars).trimRight()}…';
}
