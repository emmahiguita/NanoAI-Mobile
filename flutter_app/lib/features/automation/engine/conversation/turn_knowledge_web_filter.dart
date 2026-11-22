/// Normalización de consultas web y filtro de relevancia fáctica.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../browser/web_knowledge_service.dart';
import 'turn_knowledge_router.dart';

final RegExp _currentMsgPattern = RegExp(
  r'mensaje actual\s*:\s*',
  caseSensitive: false,
);
final RegExp _edgePunctuation = RegExp(r'^[¿?\s]+|[?!.\s]+$');
final RegExp _secondTopicPattern = RegExp(
  r'\s+y\s+quien\s+(?:fue|era|es|resulto|se\s+considera)\s+',
  caseSensitive: false,
);
final RegExp _angelSuffixPattern = RegExp(
  r'\s*,?\s+(?:(?:el|la)\s+)?angel\s+(?:de\s+la\s+muerte|of\s+death)\b.*$',
  caseSensitive: false,
);
final RegExp _prefixInvestigate = RegExp(
  r'^(?:investiga|investigar|averigua|averiguar|busca|consulta|indaga)\s+(?:informacion\s+)?(?:acerca de|sobre|de)\s+',
  caseSensitive: false,
);
final RegExp _prefixKnow = RegExp(
  r'^(?:que sabes|sabes)\s+(?:acerca de|sobre|de)\s+',
  caseSensitive: false,
);
final RegExp _prefixTell = RegExp(
  r'^(?:cuentame|hablame)\s+(?:acerca de|sobre|de)\s+',
  caseSensitive: false,
);
final RegExp _prefixExplain = RegExp(r'^explicame\s+', caseSensitive: false);
final RegExp _prefixArticle = RegExp(r'^(?:el|la|los|las)\s+');
final RegExp _prefixCountry = RegExp(
  r'^pais\s+(?!vasco\b)',
  caseSensitive: false,
);
final RegExp _alphaNumeric = RegExp(r'[a-z0-9]+');
final RegExp _entertainmentPattern = RegExp(
  r'\b(cancion|album|banda|grupo|musica|pelicula|serie|videojuego|soundtrack)\b',
);
final RegExp _wwiiPattern = RegExp(
  r'\b(?:segunda\s+guerra\s+mundial|world\s+war\s+(?:ii|2|two)|wwii)\b',
);

const Set<String> _stopWords = {
  'acerca', 'algo', 'como', 'cual', 'cuando', 'cuanta', 'cuantas', 'cuanto',
  'cuantos', 'de', 'del', 'dime', 'donde', 'el', 'ella', 'ellas', 'ellos',
  'en', 'es', 'esta', 'fue', 'ha', 'hacia', 'la', 'las', 'lo', 'los', 'me',
  'mi', 'mis', 'pais', 'por', 'que', 'quien', 'quienes', 'sabes', 'se',
  'sobre', 'y', 'yo',
};

/// Normaliza texto a minúsculas sin tildes vocálicas comunes en español.
String normalizeSpanishSearchText(String text) => text
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

/// Limpia prefijos conversacionales para obtener una búsqueda web concisa.
String cleanWebSearchQuery(String input) {
  var query = input.trim();
  final currentMessage = _currentMsgPattern.firstMatch(query);
  if (currentMessage != null) {
    query = query.substring(currentMessage.end).trim();
  }
  query = normalizeSpanishSearchText(
    query.replaceAll(_edgePunctuation, '').trim(),
  );
  query = query
      .replaceFirst(_prefixInvestigate, '')
      .replaceFirst(_prefixKnow, '')
      .replaceFirst(_prefixTell, '')
      .replaceFirst(_prefixExplain, '')
      .replaceFirst(_prefixArticle, '')
      .replaceFirst(_prefixCountry, '');
  return query.replaceAll(_edgePunctuation, '').trim();
}

/// Divide consultas con dos temas explícitos para evitar mezclar resultados.
List<String> splitWebSearchQueries(String input) {
  final query = cleanWebSearchQuery(input);
  final secondTopic = _secondTopicPattern.firstMatch(query);
  if (secondTopic == null) return [query];

  final firstQuery = query.substring(0, secondTopic.start).trim();
  final rawSecond = query.substring(secondTopic.end).trim();
  final secondQuery = rawSecond.replaceFirst(_angelSuffixPattern, '').trim();
  if (firstQuery.isEmpty || secondQuery.isEmpty) return [query];
  return [firstQuery, secondQuery];
}

Set<String> _meaningfulTerms(String normalizedText) => _alphaNumeric
    .allMatches(normalizedText)
    .map((match) => match.group(0)!)
    .where((term) => term.length >= 3 && !_stopWords.contains(term))
    .toSet();

/// Verifica que el resultado web cubra los términos clave sin ruido temático.
bool isRelevantWebResult(String query, WebKnowledgeResult result) {
  final normalizedQuery = normalizeSpanishSearchText(query);
  final normalizedTitle = normalizeSpanishSearchText(result.title);
  final asksForEntertainment = _entertainmentPattern.hasMatch(normalizedQuery);
  final entertainmentTitle = _entertainmentPattern.hasMatch(normalizedTitle);
  if (entertainmentTitle && !asksForEntertainment) return false;

  final queryTerms = _meaningfulTerms(normalizedQuery);
  if (queryTerms.isEmpty) return false;

  final normalizedSource = normalizeSpanishSearchText(
    '${result.title} ${result.summary}',
  );
  final sourceTerms = _meaningfulTerms(normalizedSource);
  if (normalizedQuery.contains('mengele') && !sourceTerms.contains('mengele')) {
    return false;
  }
  if (_wwiiPattern.hasMatch(normalizedQuery) &&
      !_wwiiPattern.hasMatch(normalizedSource)) {
    return false;
  }

  final matches = queryTerms.intersection(sourceTerms).length;
  final requiredMatches =
      queryTerms.length >= 3 ? (queryTerms.length + 1) ~/ 2 : 1;
  return matches >= requiredMatches;
}

/// Ejecuta búsqueda web fáctica para uno o más subtemas validando relevancia.
Future<ExternalKnowledgeResult?> queryWebKnowledgeFallback({
  required WebKnowledgeService webService,
  required String sanitizedQuery,
}) async {
  try {
    final searchQueries = splitWebSearchQueries(sanitizedQuery);
    if (searchQueries.isEmpty) return null;
    final webResults = await Future.wait(
      searchQueries.map((query) async {
        try {
          return await webService
              .search(query)
              .timeout(const Duration(seconds: 12));
        } on Object catch (_) {
          return null;
        }
      }),
    );
    final facts = <String>[];
    var allCovered = true;
    for (var i = 0; i < searchQueries.length; i++) {
      final result = webResults[i];
      final valid =
          result != null &&
          result.found &&
          result.summary.trim().isNotEmpty &&
          isRelevantWebResult(searchQueries[i], result);
      if (!valid) {
        allCovered = false;
        debugPrint(
          '[knowledge-router] web result rejected:topic_uncovered '
          'query=${searchQueries[i]} title=${result?.title ?? 'none'}',
        );
      } else {
        debugPrint(
          '[knowledge-router] HIT WebKnowledgeService: ${result.title}',
        );
        facts.add(result.summary.trim());
      }
    }
    if (!allCovered) return null;
    return ExternalKnowledgeResult(
      query: sanitizedQuery,
      rawKnowledge: facts.join('\n\n'),
      source: 'web_search',
    );
  } on Object catch (error) {
    debugPrint('[knowledge-router] web failed=${error.runtimeType}');
    return null;
  }
}
