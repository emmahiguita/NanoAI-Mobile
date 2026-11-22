/// Implementaciones concretas de almacenamiento para [EventDedupeStore]:
/// memoria volátil, `SharedPreferences` y SQLite transaccional vía Kotlin.
library;

import 'package:shared_preferences/shared_preferences.dart';
import '../storage/automation_db_store_client.dart';
import 'event_dedupe_codec.dart';
import 'event_dedupe_core.dart';

/// Store en memoria para previews/tests: determinista y sin persistencia en disco.
class MemoryEventDedupeStore extends EventDedupeCore {
  MemoryEventDedupeStore({
    super.ttlMs,
    super.cooldownMs,
    super.failedBackoffMs,
    super.bouncebackMs,
    super.eventCap,
    super.outboundCap,
  });

  @override
  bool get persistsToStorage => false;

  @override
  Future<void> load() async => finalizeLoad();

  @override
  Future<void> writeSnapshot(String jsonPayload) async {}
}

/// Persistencia JSON en `SharedPreferences` (tolerante a datos corruptos legacy).
class SharedPrefsEventDedupeStore extends EventDedupeCore {
  static const _key = 'automation.event_dedupe.v1';

  SharedPrefsEventDedupeStore({
    super.ttlMs,
    super.cooldownMs,
    super.failedBackoffMs,
    super.bouncebackMs,
    super.eventCap,
    super.outboundCap,
  });

  @override
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        decodeDedupeSnapshot(raw, eventsOut: events, outboundOut: outbound);
      }
    } on Object {
      // Store corrupto o esquema viejo: arrancar limpio sin datos fabricados.
    }
    finalizeLoad();
  }

  @override
  Future<void> writeSnapshot(String jsonPayload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonPayload);
  }
}

/// Persistencia transaccional en SQLite (WAL) con migración única desde `SharedPreferences`.
class SqliteEventDedupeStore extends EventDedupeCore {
  static const _section = 'dedupe';
  static const _legacyKey = 'automation.event_dedupe.v1';

  SqliteEventDedupeStore({
    super.ttlMs,
    super.cooldownMs,
    super.failedBackoffMs,
    super.bouncebackMs,
    super.eventCap,
    super.outboundCap,
  });

  Future<void>? _loading;

  @override
  Future<void> load() => _loading ??= _load().catchError((Object error) {
    _loading = null;
    throw error;
  });

  Future<void> _load() async {
    try {
      var raw = await AutomationDbStoreClient.instance.requiredSection(_section);
      raw ??= await _migrateLegacy();
      if (raw != null && raw.isNotEmpty) {
        decodeDedupeSnapshot(raw, eventsOut: events, outboundOut: outbound);
      }
    } on Object {
      events.clear();
      outbound.clear();
      rethrow; // Un ledger corrupto no puede autorizar envíos como instalación nueva.
    }
    finalizeLoad();
  }

  Future<String?> _migrateLegacy() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_legacyKey);
    if (raw == null || raw.isEmpty) return null;
    final ok = await AutomationDbStoreClient.instance.putSection(_section, raw);
    if (!ok) throw StateError('Dedupe migration persistence rejected');
    await prefs.remove(_legacyKey);
    return raw;
  }

  @override
  Future<void> writeSnapshot(String jsonPayload) async {
    final saved = await AutomationDbStoreClient.instance.putSection(
      _section,
      jsonPayload,
    );
    if (!saved) throw StateError('No se pudo persistir dedupe');
  }
}
