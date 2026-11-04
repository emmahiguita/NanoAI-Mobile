import '../../../engine/business/business_text_matcher.dart';

/// Normaliza acentos y espacios para buscar nombres, categorías y referencias.
String storeSearchKey(String value) =>
    normalizeText(value.trim()).replaceAll(RegExp(r'\s+'), ' ');

/// Permite que cada término coincida en un campo distinto de la ficha.
bool storeMatches(String query, Iterable<String> fields) {
  final key = storeSearchKey(query);
  if (key.isEmpty) return true;
  final text = storeSearchKey(fields.join(' '));
  return key.split(' ').every(text.contains);
}
