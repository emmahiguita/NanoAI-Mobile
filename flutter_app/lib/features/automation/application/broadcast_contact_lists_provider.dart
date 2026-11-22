import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/broadcast_contact_list.dart';

/// QUÉ HACE: Repositorio persistente para listas de difusión segmentadas.
///
/// CÓMO FUNCIONA:
/// - Almacena hasta [maxLists] listas en SharedPreferences ordenadas por actualización.
/// - Evita duplicados en los destinatarios preservando el orden original.
class BroadcastContactListsRepository {
  const BroadcastContactListsRepository();
  static const storageKey = 'nano_broadcast_contact_lists_v1';
  static const int maxLists = 50;
  static const instance = BroadcastContactListsRepository();

  Future<List<BroadcastContactList>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(storageKey);
      if (rawList == null || rawList.isEmpty) return const [];
      final parsed = rawList
          .map((item) {
            try {
              return BroadcastContactList.fromJson(item);
            } catch (_) {
              return null;
            }
          })
          .whereType<BroadcastContactList>()
          .where((l) => l.id.isNotEmpty)
          .toList();
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAll(List<BroadcastContactList> lists) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final capped = lists.take(maxLists).map((e) => e.toJson()).toList();
      await prefs.setStringList(storageKey, capped);
    } catch (_) {}
  }
}

class BroadcastContactListsNotifier
    extends StateNotifier<List<BroadcastContactList>> {
  BroadcastContactListsNotifier([
    this._repo = BroadcastContactListsRepository.instance,
  ]) : super(const []) {
    _ready = _init();
  }

  final BroadcastContactListsRepository _repo;
  late final Future<void> _ready;

  Future<void> _init() async {
    state = await _repo.loadAll();
  }

  /// Crea o actualiza una lista segmentada de contactos sin duplicados.
  Future<BroadcastContactList> saveList({
    String? id,
    required String name,
    required List<String> recipients,
  }) async {
    await _ready;
    final cleanName = name.trim();
    final uniqueRecipients = recipients
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    final now = DateTime.now();
    final existingIndex = id == null
        ? -1
        : state.indexWhere((element) => element.id == id);

    final BroadcastContactList target;
    final next = List<BroadcastContactList>.from(state);
    if (existingIndex >= 0) {
      target = next[existingIndex].copyWith(
        name: cleanName,
        recipients: uniqueRecipients,
        updatedAt: now,
      );
      next.removeAt(existingIndex);
      next.insert(0, target);
    } else {
      target = BroadcastContactList(
        id: 'bcl_${now.microsecondsSinceEpoch}',
        name: cleanName,
        recipients: uniqueRecipients,
        createdAt: now,
        updatedAt: now,
      );
      next.insert(0, target);
    }
    state = next;
    await _repo.saveAll(next);
    return target;
  }

  /// Renombra una lista existente esperando a que el estado inicial haya cargado.
  Future<void> renameList(String id, String newName) async {
    await _ready;
    final clean = newName.trim();
    if (clean.isEmpty) return;
    final next = state
        .map(
          (l) => l.id == id
              ? l.copyWith(name: clean, updatedAt: DateTime.now())
              : l,
        )
        .toList();
    state = next;
    await _repo.saveAll(next);
  }

  /// Elimina una lista segmentada por su ID.
  Future<void> deleteList(String id) async {
    await _ready;
    final next = state.where((l) => l.id != id).toList();
    state = next;
    await _repo.saveAll(next);
  }

  /// Reordena las listas de difusión de forma interactiva y guarda el nuevo orden.
  Future<void> reorderLists(int oldIndex, int newIndex) async {
    await _ready;
    if (oldIndex < 0 || oldIndex >= state.length) return;
    var targetIndex = newIndex;
    if (targetIndex > oldIndex) targetIndex -= 1;
    if (targetIndex < 0 || targetIndex >= state.length) return;
    final next = List<BroadcastContactList>.from(state);
    final moved = next.removeAt(oldIndex);
    next.insert(targetIndex, moved);
    state = next;
    await _repo.saveAll(next);
  }

  /// Mueve un contacto desde una lista origen hacia otra lista destino.
  Future<void> moveRecipient({
    required String recipient,
    required String fromListId,
    required String toListId,
  }) async {
    await _ready;
    if (fromListId == toListId) return;
    final now = DateTime.now();
    final next = state.map((list) {
      if (list.id == fromListId) {
        return list.copyWith(
          recipients: list.recipients.where((r) => r != recipient).toList(),
          updatedAt: now,
        );
      }
      if (list.id == toListId) {
        final updated = <String>{...list.recipients, recipient}.toList();
        return list.copyWith(recipients: updated, updatedAt: now);
      }
      return list;
    }).toList();
    state = next;
    await _repo.saveAll(next);
  }
}

final broadcastContactListsProvider =
    StateNotifierProvider<
      BroadcastContactListsNotifier,
      List<BroadcastContactList>
    >((ref) => BroadcastContactListsNotifier());
