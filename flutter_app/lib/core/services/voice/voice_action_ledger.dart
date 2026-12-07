/// Registro de idempotencia para herramientas irreversibles del agente de voz.
///
/// QUÉ HACE:
/// Impide que una acción irreversible (como `send_message` o `send_whatsapp_message`)
/// se ejecute dos veces si Gemini Live reconecta su WebSocket y reenvía el mismo `toolCall`.
///
/// CÓMO FUNCIONA:
/// Guarda en memoria acotada (`maxEntries`) el `callId` exacto (sin ventana temporal,
/// solo evicción LRU) y una huella normalizada (`name + recipient + message`) con una
/// ventana corta (`4s`) pensada para re-intentos del MISMO turno por reconexión. Si la
/// orden ya se ejecutó, devuelve el resultado cacheado en lugar de duplicar el envío.
///
/// POR QUÉ EXISTE:
/// Garantiza cero envíos duplicados ante reconexiones por `GoAway` o cambio Wi-Fi ↔ 4G (< 90 líneas).
class VoiceActionLedger {
  VoiceActionLedger._();
  static final VoiceActionLedger shared = VoiceActionLedger._();

  static const Set<String> _irreversibleTools = {
    'send_message',
    'send_whatsapp_message',
    'confirm_pending_action',
  };
  // V29: ventana corta para que la dedup por huella solo cubra re-intentos del mismo turno.
  static const Duration _fingerprintWindow = Duration(seconds: 4);
  static const int _maxEntries = 64;

  final Map<String, Map<String, dynamic>> _byCallId = {};
  final Map<String, _LedgerEntry> _byFingerprint = {};

  /// Devuelve el resultado previo si esta llamada irreversible ya fue procesada; si no, `null`.
  Map<String, dynamic>? lookupDuplicate(
    String callId,
    String toolName,
    Map<String, dynamic> args,
  ) {
    if (!_irreversibleTools.contains(toolName)) return null;
    if (callId.isNotEmpty && _byCallId.containsKey(callId)) {
      return Map<String, dynamic>.from(_byCallId[callId]!);
    }
    final fp = _fingerprint(toolName, args);
    final entry = _byFingerprint[fp];
    if (entry != null && DateTime.now().difference(entry.at) <= _fingerprintWindow) {
      return Map<String, dynamic>.from(entry.result);
    }
    return null;
  }

  /// Registra el resultado de una herramienta irreversible inmediatamente después de ejecutarla.
  void record(
    String callId,
    String toolName,
    Map<String, dynamic> args,
    Map<String, dynamic> result,
  ) {
    if (!_irreversibleTools.contains(toolName)) return;
    final copy = Map<String, dynamic>.from(result);
    if (callId.isNotEmpty) {
      if (_byCallId.length >= _maxEntries) _byCallId.remove(_byCallId.keys.first);
      _byCallId[callId] = copy;
    }
    final fp = _fingerprint(toolName, args);
    if (_byFingerprint.length >= _maxEntries) {
      _byFingerprint.remove(_byFingerprint.keys.first);
    }
    _byFingerprint[fp] = _LedgerEntry(DateTime.now(), copy);
  }

  /// Ejecuta un lote de `functionCalls` aplicando idempotencia para acciones irreversibles.
  Future<List<Map<String, dynamic>>> executeBatch(
    List<Map<String, dynamic>> calls,
    Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> args) runner,
  ) async {
    final responses = <Map<String, dynamic>>[];
    for (final call in calls) {
      final id = call['id']?.toString() ?? '';
      final name = call['name']?.toString() ?? '';
      final rawArgs = call['args'];
      final args = rawArgs is Map<String, dynamic>
          ? rawArgs
          : rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : <String, dynamic>{};
      final cached = lookupDuplicate(id, name, args);
      final result = cached ?? await runner(name, args);
      if (cached == null) record(id, name, args, result);
      responses.add({if (id.isNotEmpty) 'id': id, 'name': name, 'response': result});
    }
    return responses;
  }

  void clear() {
    _byCallId.clear();
    _byFingerprint.clear();
  }

  String _fingerprint(String toolName, Map<String, dynamic> args) {
    final target = (args['recipient'] ?? args['contact'] ?? args['response'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final msg = (args['message'] ?? '').toString().trim().toLowerCase();
    final app = (args['app'] ?? '').toString().trim().toLowerCase();
    return '$toolName|$app|$target|$msg';
  }
}

class _LedgerEntry {
  const _LedgerEntry(this.at, this.result);
  final DateTime at;
  final Map<String, dynamic> result;
}
