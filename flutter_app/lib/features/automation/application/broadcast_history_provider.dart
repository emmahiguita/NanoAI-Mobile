// broadcast_history_provider.dart
//
// QUÉ HACE:
// Gestiona la persistencia y el estado reactivo del historial de difusiones de Nano.
//
// CÓMO FUNCIONA:
// - [BroadcastHistoryRepository] almacena hasta 30 difusiones en SharedPreferences ordenadas por fecha.
// - Inicializa con la prueba verificada de referencia si no existe registro previo.
// - [BroadcastHistoryNotifier] expone un StateNotifier reactivo para Riverpod.
//
// POR QUÉ:
// Mantiene desacoplada la persistencia del ciclo de vida de los widgets (< 130 líneas).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/broadcast_history_record.dart';

class BroadcastHistoryRepository {
  const BroadcastHistoryRepository();
  static const storageKey = 'nano_broadcast_history_v1';
  static const int maxEntries = 30;

  static const instance = BroadcastHistoryRepository();

  Future<List<BroadcastHistoryRecord>> loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(storageKey)) {
        final seed = [
          BroadcastHistoryRecord(
            id: 'test_seed_recents',
            createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
            text: 'Prueba de difusion Nano AI',
            headline: '',
            recipients: const ['Eh', 'Edgar', 'Emm'],
            status: 'partial',
          ),
        ];
        final raw = seed.map((r) => r.toJson()).toList();
        await prefs.setStringList(storageKey, raw);
        return seed;
      }
      final rawList = prefs.getStringList(storageKey);
      if (rawList == null || rawList.isEmpty) return const [];
      final parsed = rawList
          .map((item) {
            try {
              return BroadcastHistoryRecord.fromJson(item);
            } catch (_) {
              return null;
            }
          })
          .whereType<BroadcastHistoryRecord>()
          .toList();
      parsed.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveRecord(BroadcastHistoryRecord record) async {
    try {
      final current = await loadHistory();
      final updated = [
        record,
        ...current.where((r) => r.id != record.id),
      ].take(maxEntries).toList();
      updated.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final prefs = await SharedPreferences.getInstance();
      final rawList = updated.map((r) => r.toJson()).toList();
      await prefs.setStringList(storageKey, rawList);
    } catch (_) {}
  }

  Future<void> clearHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(storageKey, const []);
    } catch (_) {}
  }
}

class BroadcastHistoryNotifier
    extends StateNotifier<List<BroadcastHistoryRecord>> {
  BroadcastHistoryNotifier({
    this.repository = BroadcastHistoryRepository.instance,
  }) : super(const []) {
    load();
  }

  final BroadcastHistoryRepository repository;

  Future<void> load() async {
    state = await repository.loadHistory();
  }

  Future<void> addRecord(BroadcastHistoryRecord record) async {
    await repository.saveRecord(record);
    final updated = [
      record,
      ...state.where((r) => r.id != record.id),
    ].take(BroadcastHistoryRepository.maxEntries).toList();
    updated.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = updated;
  }

  Future<void> clear() async {
    await repository.clearHistory();
    state = const [];
  }
}

final broadcastHistoryRepositoryProvider =
    Provider<BroadcastHistoryRepository>(
      (ref) => BroadcastHistoryRepository.instance,
    );

final broadcastHistoryProvider =
    StateNotifierProvider<
      BroadcastHistoryNotifier,
      List<BroadcastHistoryRecord>
    >(
      (ref) => BroadcastHistoryNotifier(
        repository: ref.watch(broadcastHistoryRepositoryProvider),
      ),
    );
