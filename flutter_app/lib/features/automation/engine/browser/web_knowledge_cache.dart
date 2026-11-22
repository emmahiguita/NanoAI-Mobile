import 'dart:collection';

import 'web_knowledge_service.dart' show WebKnowledgeResult;

/// Caché LRU con expiración TTL en memoria para resultados de [WebKnowledgeService].
///
/// Evita repetir peticiones HTTP concurrentes a Brave/SearXNG/Wikipedia/DuckDuckGo
/// ante consultas equivalentes en una misma sesión, reduciendo latencia y uso de red.
class WebKnowledgeCache {
  WebKnowledgeCache({
    this.maxEntries = 48,
    this.ttl = const Duration(minutes: 10),
    DateTime Function()? clock,
  }) : assert(maxEntries > 0),
       _clock = clock ?? DateTime.now;

  final int maxEntries;
  final Duration ttl;
  final DateTime Function() _clock;
  final LinkedHashMap<String, _CacheEntry> _entries = LinkedHashMap();

  /// Normaliza la consulta para maximizar aciertos de caché sin alterar semántica.
  static String normalizeKey(String query) =>
      query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Retorna el resultado vigente o `null` si no existe o expiró su TTL.
  WebKnowledgeResult? get(String query) {
    final key = normalizeKey(query);
    if (key.isEmpty) return null;
    final entry = _entries.remove(key);
    if (entry == null) return null;
    if (_clock().difference(entry.storedAt) > ttl) {
      return null;
    }
    // Reinsertar al final para mantener orden LRU.
    _entries[key] = entry;
    return entry.result;
  }

  /// Almacena únicamente resultados válidos (`found == true`) respetando [maxEntries].
  void put(String query, WebKnowledgeResult result) {
    if (!result.found) return;
    final key = normalizeKey(query);
    if (key.isEmpty) return;
    _entries.remove(key);
    if (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = _CacheEntry(result: result, storedAt: _clock());
  }

  /// Limpia todas las entradas almacenadas en caché.
  void clear() => _entries.clear();

  int get length => _entries.length;
}

class _CacheEntry {
  const _CacheEntry({required this.result, required this.storedAt});

  final WebKnowledgeResult result;
  final DateTime storedAt;
}
