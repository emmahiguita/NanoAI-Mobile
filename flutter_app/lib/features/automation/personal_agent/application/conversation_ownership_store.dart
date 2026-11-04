/// PERSONA-HANDOFF-03 — store de ownership por conversación.
///
/// Contrato puro (consultas síncronas: el DecisionEngine decide en caliente):
/// PERSONA-STORAGE-04 aporta la implementación SQLite (sección "ownership",
/// mismo patrón de reemplazo atómico que dedupe/rate/memory).
library;

import 'dart:convert';

import '../../engine/messaging/conversation_identity_model.dart'
    show canonicalConversationId;
import '../../engine/storage/automation_db_store_client.dart';
import '../domain/conversation_owner.dart';

abstract interface class ConversationOwnershipStore {
  /// Dueño actual de la conversación. null = nunca hubo control humano
  /// explícito → el bot es dueño por defecto.
  ConversationOwnership? ownershipFor(String conversationId);

  /// Declara el control: humano toma la conversación o la devuelve al bot.
  /// Devuelve el estado resultante.
  Future<ConversationOwnership> setOwner(
    String conversationId,
    ConversationOwner owner, {
    int? nowMs,
  });

  /// Devuelve el control al bot (atajo de [setOwner]).
  Future<ConversationOwnership> release(String conversationId);
}

/// PERSONA-STORAGE-04 — ownership durable: cache en memoria (consultas
/// síncronas) + persistencia en la sección "ownership" de SQLite. La barrera
/// global de hidratación llama [load] antes del primer evento del pipeline.
final class SqliteConversationOwnershipStore
    implements ConversationOwnershipStore {
  final Map<String, ConversationOwnership> _byConversation = {};

  Future<void>? _loading;
  Future<void> _writes = Future<void>.value();
  final Map<String, int> _revisions = {};

  Future<void> load() => _loading ??= _load().catchError((error) {
    _loading = null;
    throw error;
  });

  Future<void> _load() async {
    final raw = await AutomationDbStoreClient.instance.requiredSection(
      'ownership',
    );
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final loaded = <String, ConversationOwnership>{};
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (entry.key is! String ||
            value is! Map ||
            value['owner'] is! String ||
            value['updatedAtMs'] is! int) {
          continue;
        }
        final owner = _parseOwner(value['owner'] as String);
        if (owner == null) continue;
        final conversationId = canonicalConversationId(entry.key as String);
        if (conversationId.isEmpty) continue;
        loaded[conversationId] = ConversationOwnership(
          conversationId: conversationId,
          owner: owner,
          updatedAtMs: value['updatedAtMs'] as int,
        );
      }
      _byConversation.addAll(loaded);
    } catch (_) {
      // Tolera formatos antiguos o corruptos sin tumbar el hilo visual
    }
  }

  @override
  ConversationOwnership? ownershipFor(String conversationId) {
    final id = canonicalConversationId(conversationId);
    return id.isEmpty ? null : _byConversation[id];
  }

  @override
  Future<ConversationOwnership> setOwner(
    String conversationId,
    ConversationOwner owner, {
    int? nowMs,
  }) async {
    final id = canonicalConversationId(conversationId);
    if (id.isEmpty) {
      throw StateError('Conversation identity is unavailable');
    }
    await setOwnersBatch([id], owner, nowMs: nowMs);
    return _byConversation[id] ??
        ConversationOwnership(
          conversationId: id,
          owner: owner,
          updatedAtMs: nowMs ?? DateTime.now().millisecondsSinceEpoch,
        );
  }

  /// Actualiza múltiples identidades en memoria en una sola pasada y ejecuta
  /// una única escritura atómica en SQLite para máxima velocidad en lotes.
  Future<void> setOwnersBatch(
    Iterable<String> conversationIds,
    ConversationOwner owner, {
    int? nowMs,
  }) {
    final ts = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final ids = <String>{};
    for (final raw in conversationIds) {
      final id = canonicalConversationId(raw);
      if (id.isNotEmpty) ids.add(id);
    }
    if (ids.isEmpty) {
      return Future.error(StateError('Conversation identity is unavailable'));
    }

    final batchRevs = <String, int>{};
    for (final id in ids) {
      final rev = (_revisions[id] ?? 0) + 1;
      _revisions[id] = rev;
      batchRevs[id] = rev;
      _byConversation[id] = ConversationOwnership(
        conversationId: id,
        owner: owner,
        updatedAtMs: ts,
      );
    }

    final write = _writes.then((_) async {
      final hasActiveRev = batchRevs.entries.any(
        (e) => _revisions[e.key] == e.value,
      );
      if (!hasActiveRev) return;
      final snapshot = Map<String, ConversationOwnership>.of(_byConversation);
      final ok = await AutomationDbStoreClient.instance.putSection(
        'ownership',
        jsonEncode({
          for (final entry in snapshot.entries)
            entry.key: {
              'owner': entry.value.owner.name,
              'updatedAtMs': entry.value.updatedAtMs,
            },
        }),
      );
      if (!ok) throw StateError('Ownership persistence rejected');
    });
    _writes = write.catchError((Object _) {});
    return write;
  }

  @override
  Future<ConversationOwnership> release(String conversationId) =>
      setOwner(conversationId, ConversationOwner.bot);

  static ConversationOwner? _parseOwner(String name) {
    for (final owner in ConversationOwner.values) {
      if (owner.name == name) return owner;
    }
    return null;
  }
}
