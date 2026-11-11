// personal_memory_fact_helpers.dart
//
// QUÉ HACE:
// Funciones auxiliares de búsqueda temática y extracción de referentes en
// `PersonalMemory` (SQLite) y `ConversationMemory` para `PersonalMemoryFactResolver`.
//
// POR QUÉ:
// Mantiene `personal_memory_fact_resolver.dart` por debajo de 180 líneas (SOLID - SRP).

library;

import '../../engine/business/fact_selector.dart'
    show normalizeText, tokenizeText;
import '../../engine/messaging/conversation_memory.dart';
import '../../engine/messaging/social_context_retriever.dart';
import '../domain/owner_live_fact_guard.dart';
import '../domain/personal_memory.dart';
import 'persona_repository.dart';

typedef PersonalMemorySource =
    Future<List<PersonalMemory>> Function({String? scopeKey, int limit});

abstract final class PersonalMemoryFactHelpers {
  /// Recupera hechos vigentes del chat y del dueño para el camino de respuesta directa.
  static Future<List<PersonalMemory>> findMatchingMemories({
    PersonalMemorySource? memorySource,
    required String conversationId,
    required String query,
    required List<String> topics,
    required double minScore,
  }) async {
    try {
      final fetch =
          memorySource ?? PersonaRepository.instance.listPersonalMemories;
      final scope = personalizationScope(conversationId);
      final raw = <PersonalMemory>[
        if (scope != 'owner') ...await fetch(scopeKey: scope, limit: 50),
        ...await fetch(scopeKey: 'owner', limit: 80),
      ];
      if (raw.isEmpty) return const [];

      final now = DateTime.now().millisecondsSinceEpoch;
      final active = PersonalMemory.resolveSupersession(raw).where((m) {
        if (!m.enabled || (m.scopeKey != scope && m.scopeKey != 'owner')) {
          return false;
        }
        if (m.kind == 'stylePreference' ||
            m.lifecycleAt(now) != MemoryLifecycleState.current) {
          return false;
        }
        return FactualEvidenceLevel.fromMemoryKind(m.kind).canAssertStableFact;
      });

      final scored = <(PersonalMemory, double)>[];
      for (final m in active) {
        final combined = '${m.key} ${m.value}';
        var score = SocialContextRetriever.scoreThematicRelevance(
          query,
          combined,
        );
        final normalized =
            ' ${tokenizeText(normalizeText(combined)).join(' ')} ';
        for (final topic in topics) {
          final key = tokenizeText(normalizeText(topic)).join(' ');
          if (key.isNotEmpty && normalized.contains(' $key ')) score += 0.35;
        }
        if (score <= 0) continue;
        if (m.scopeKey == scope && scope != 'owner') score += 0.15;
        if (score >= minScore) scored.add((m, score));
      }
      scored.sort((a, b) => b.$2.compareTo(a.$2));
      return scored.map((e) => e.$1).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  // QUÉ HACE: Extrae hasta 3 palabras-clave temáticas de los últimos turnos de conversación.
  // CÓMO FUNCIONA: Itera la memoria en reverso, omite entradas muy cortas o iguales al texto actual,
  //   extrae la primera palabra significativa (≤25 chars) de cada entrada como keyword.
  // POR QUÉ: Limita el texto visible en las preguntas de aclaración.
  static List<String> extractConversationTopics(
    ConversationMemory? memory, {
    required String currentText,
  }) {
    if (memory == null || memory.entries.isEmpty) return <String>[];
    final results = <String>[];
    final normCurrent = normalizeText(currentText);
    for (final entry in memory.entries.reversed) {
      final norm = normalizeText(entry.text);
      if (norm.isEmpty || norm == normCurrent) continue;
      final words = tokenizeText(norm).where((w) => w.length >= 3).toList();
      if (words.length < 2) continue;
      // Tomar la primera palabra clave significativa (≤25 chars) como topic.
      final keyword = words.firstWhere(
        (w) => w.length >= 4 && !_stopWords.contains(w),
        orElse: () => words.first,
      );
      final topic = keyword.length <= 25 ? keyword : keyword.substring(0, 25);
      if (!results.contains(topic)) results.add(topic);
      if (results.length >= 3) break;
    }
    return results;
  }

  // Palabras vacías que no aportan valor como tópico.
  static const _stopWords = {
    'que',
    'con',
    'para',
    'por',
    'los',
    'las',
    'del',
    'una',
    'uno',
    'como',
    'esta',
    'este',
    'esto',
    'ese',
    'esa',
    'hay',
    'ser',
    'son',
    'tiene',
    'puede',
    'bien',
    'mal',
    'mas',
    'muy',
    'todo',
    'cada',
  };

  static String shortenTopic(String raw) =>
      raw.length <= 70 ? raw : '${raw.substring(0, 67)}...';
}
