import 'dart:async';

import '../../../core/context/nano_context_hub.dart';
import '../../../core/services/conversational/conversational_intent_matcher.dart';

/// Puente entre el flujo de chat y [NanoContextHub] persistente en disco.
///
/// Recupera recuerdos relevantes entre sesiones en la fase de contexto del turno
/// y persiste turnos sustantivos sin bloquear ni fallar si el disco no está listo.
class ChatPersistentMemory {
  ChatPersistentMemory([NanoContextHub? hub]) : _hub = hub ?? NanoContextHub();

  static final ChatPersistentMemory instance = ChatPersistentMemory();

  final NanoContextHub _hub;

  /// Consulta recuerdos persistentes relevantes para [query] (excluyendo saludos).
  Future<String> recallFor(String query, {int limit = 3}) async {
    final clean = query.trim();
    if (clean.length < 4) return '';
    try {
      final hits = await _hub.search(
        NanoContextQuery(text: clean, limit: limit),
      );
      if (hits.isEmpty) return '';
      return hits
          .map((hit) {
            final text = hit.record.text.trim();
            final clipped = text.length <= 220
                ? text
                : '${text.substring(0, 220).trimRight()}…';
            return '[Memoria persistente] $clipped';
          })
          .join('\n');
    } catch (_) {
      return '';
    }
  }

  /// Guarda un turno sustantivo en [NanoContextHub] en segundo plano.
  void rememberTurn({
    required String sessionId,
    required String userText,
    required String assistantText,
  }) {
    final cleanUser = userText.trim();
    final cleanAi = assistantText.trim();
    if (cleanUser.length < 6 || cleanAi.length < 6) return;
    final lower = cleanUser.toLowerCase();
    if (ConversationalIntentMatcher.isGreetingOnly(lower) ||
        ConversationalIntentMatcher.isThanks(lower) ||
        ConversationalIntentMatcher.isFarewell(lower)) {
      return;
    }

    final now = DateTime.now().toUtc();
    final id = 'chat_${now.microsecondsSinceEpoch}';
    final combined = 'Usuario: $cleanUser\nNano: $cleanAi';
    final safeText = combined.length <= 2000
        ? combined
        : '${combined.substring(0, 2000).trimRight()}…';

    unawaited(
      _hub
          .ingest([
            NanoContextRecord(
              id: id,
              text: safeText,
              createdAt: now,
              role: 'turn',
              provenance: NanoContextProvenance(
                provider: 'nano_chat',
                sourceId: sessionId,
                sourceKind: NanoContextSourceKind.nanoChat,
                capturedAt: now,
                authority: NanoContextAuthority.historical,
                conversationId: sessionId,
              ),
            ),
          ])
          .catchError((_) {}),
    );
  }
}
