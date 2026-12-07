/// Registro estructurado de operaciones ejecutadas por voz (Observabilidad).
///
/// QUÉ HACE: almacena un historial acotado (ring-buffer) de cada operación
/// con `operationId`, tipo, estado final, duración, evidencia y recuperación.
/// CÓMO FUNCIONA: registra entradas inmutables al completar cada turno del
/// `VoiceActionOrchestrator` y emite una traza concisa en `debugPrint`.
/// POR QUÉ EXISTE: permite auditar fallos, latencias y evitar falsos positivos
/// sin acoplar el orquestador a almacenamiento en disco (< 70 líneas, SRP).
library;

import 'package:flutter/foundation.dart';

import 'voice_action_models.dart';

class VoiceOperationRecord {
  const VoiceOperationRecord({
    required this.operationId,
    required this.kind,
    required this.state,
    required this.durationMs,
    required this.evidence,
    required this.timestamp,
    this.failureCause,
  });

  final String operationId;
  final VoiceActionKind kind;
  final VoiceActionState state;
  final int durationMs;
  final String evidence;
  final DateTime timestamp;
  final String? failureCause;
}

final class VoiceActionAuditLog {
  static const int maxEntries = 80;
  final List<VoiceOperationRecord> _records = [];

  List<VoiceOperationRecord> get records => List.unmodifiable(_records);

  void record({
    required VoiceActionOperation operation,
    required VoiceActionResult result,
    String? failureCause,
  }) {
    final entry = VoiceOperationRecord(
      operationId: operation.operationId,
      kind: operation.kind,
      state: result.state,
      durationMs: result.durationMs,
      evidence: result.evidence,
      timestamp: DateTime.now(),
      failureCause: failureCause,
    );
    _records.add(entry);
    if (_records.length > maxEntries) _records.removeAt(0);
    debugPrint(
      '[voice-op] id=${entry.operationId} kind=${entry.kind.name} '
      'state=${entry.state.name} ms=${entry.durationMs} '
      'ev="${entry.evidence}"'
      '${failureCause != null ? ' cause="$failureCause"' : ''}',
    );
  }
}
