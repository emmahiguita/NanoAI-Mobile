/// WA-PROD-02 — cliente Dart multiplataforma del AutomationStore (SQLite / Rust).
///
/// QUÉ HACE: Expone operaciones atómicas por sección (`loadAll`, `get`, `put`) y salud de escritura.
/// CÓMO FUNCIONA: Delega en `AutomationStoreChannel` (Rust FFI en Windows, MethodChannel en móvil).
/// POR QUÉ: Desacopla secciones base, conversaciones y ocurrencias en archivos < 200 líneas.
library;

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter/services.dart';

import 'automation_store_channel.dart';

part 'automation_store_read.dart';
part 'automation_db_conversations.part.dart';
part 'automation_db_occurrences.part.dart';

class AutomationDbStoreClient {
  AutomationDbStoreClient._();

  static final AutomationDbStoreClient instance = AutomationDbStoreClient._();

  static const _channel = AutomationStoreChannel();

  bool _isHealthy = true;
  int _failedWriteCount = 0;
  String? _lastError;
  final ValueNotifier<bool> isHealthyNotifier = ValueNotifier<bool>(true);

  bool get isHealthy => _isHealthy;
  int get failedWriteCount => _failedWriteCount;
  String? get lastError => _lastError;

  void _recordSuccess() {
    if (!_isHealthy || _failedWriteCount > 0) {
      _isHealthy = true;
      _failedWriteCount = 0;
      _lastError = null;
      isHealthyNotifier.value = true;
    }
  }

  void _recordFailure(Object error) {
    _failedWriteCount++;
    _lastError = '$error';
    if (_isHealthy && _failedWriteCount >= 3) {
      _isHealthy = false;
      isHealthyNotifier.value = false;
    }
  }

  /// Snapshot completo de secciones (load único al arrancar un engine).
  Future<Map<String, String>> loadAll() async {
    try {
      return (await _channel.invokeMapMethod<String, String>('loadAll') ??
              const <String, String>{})
          .cast<String, String>();
    } on Object catch (error) {
      debugPrint('[automation-store] loadAll falló: $error');
      return const {};
    }
  }

  Future<String?> requiredSection(String key) async {
    for (var attempt = 0; attempt < 8; attempt++) {
      try {
        return await _channel
            .invokeMethod<String>('get', {'key': key})
            .timeout(const Duration(seconds: 4));
      } on MissingPluginException {
        if (attempt == 7) {
          debugPrint(
            '[automation-store] requiredSection($key) canal nativo no listo, fallback graceful',
          );
          return null;
        }
        final delayMs = 40 * (1 << attempt);
        await Future<void>.delayed(
          Duration(milliseconds: delayMs.clamp(40, 1000)),
        );
      } catch (error) {
        debugPrint('[automation-store] requiredSection($key) falló: $error');
        return null;
      }
    }
    return null;
  }

  /// Reemplazo atómico de la sección. false = rechazada (whitelist/tamaño).
  Future<bool> putSection(String key, String json) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('put', {
            'key': key,
            'json': json,
          }) ??
          false;
      if (ok) {
        _recordSuccess();
      } else {
        _recordFailure('put($key) retornó false');
      }
      return ok;
    } on Object catch (error) {
      debugPrint('[automation-store] put($key) falló: $error');
      _recordFailure(error);
      return false;
    }
  }

  /// WA-EVLOG-01 — bitácora append-only del pipeline (auditoría local).
  Future<bool> appendPipelineEvent({
    required String conversationId,
    required String kind,
    required String detail,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('appendEvent', {
            'convId': conversationId,
            'kind': kind,
            'detail': detail,
          }) ??
          false;
    } on Object catch (error) {
      debugPrint('[automation-store] appendEvent falló: $error');
      return false;
    }
  }
}
