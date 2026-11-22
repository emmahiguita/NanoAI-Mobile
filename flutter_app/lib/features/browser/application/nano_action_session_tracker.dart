// nano_action_session_tracker.dart — Máquina de estados para sesiones de acción web y pausa humana.
// QUÉ HACE: Gestiona el ciclo de vida (RUNNING, WAITING_USER, RESUMING, COMPLETED, FAILED)
// de las acciones evaluadas por NanoSecureActionGateway conservando su contexto.
// CÓMO FUNCIONA: Almacena el estado inmutable por sesión y permite reanudar tras confirmación.
// POR QUÉ: Separa la persistencia de sesión del firewall de permisos (< 199 líneas).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Estados canónicos de una acción supervisada por el gateway de seguridad.
enum NanoActionSessionState {
  running,
  waitingUser,
  resuming,
  completed,
  failed,
}

/// Registro inmutable del contexto y estado de una sesión de acción web.
class NanoActionSessionRecord {
  final String id;
  final String toolName;
  final Uri? origin;
  final Map<String, Object?> arguments;
  final NanoActionSessionState state;
  final String? reason;
  final DateTime updatedAt;

  const NanoActionSessionRecord({
    required this.id,
    required this.toolName,
    required this.origin,
    required this.arguments,
    required this.state,
    required this.updatedAt,
    this.reason,
  });

  /// Crea una copia actualizada del registro cambiando su estado y marca temporal.
  NanoActionSessionRecord copyWith({
    NanoActionSessionState? state,
    String? reason,
    DateTime? updatedAt,
  }) =>
      NanoActionSessionRecord(
        id: id,
        toolName: toolName,
        origin: origin,
        arguments: arguments,
        state: state ?? this.state,
        reason: reason ?? this.reason,
        updatedAt: updatedAt ?? DateTime.now(),
      );
}

/// Controlador de sesiones de automatización con soporte de pausa y reanudación humana.
class NanoActionSessionTracker {
  static const int _maxRetainedSessions = 50;
  final Map<String, NanoActionSessionRecord> _sessions = {};
  int _counter = 0;

  /// Obtiene una sesión por su identificador, si sigue retenida.
  NanoActionSessionRecord? getSession(String id) => _sessions[id];

  /// Lista todas las sesiones que actualmente esperan confirmación o acción del usuario.
  List<NanoActionSessionRecord> get waitingSessions => _sessions.values
      .where((s) => s.state == NanoActionSessionState.waitingUser)
      .toList(growable: false);

  /// Inicia una nueva sesión en `running` o transiciona una existente a `resuming`.
  NanoActionSessionRecord startOrResume({
    String? sessionId,
    required String toolName,
    required Uri? origin,
    required Map<String, Object?> arguments,
    bool isResuming = false,
  }) {
    final existing = sessionId != null ? _sessions[sessionId] : null;
    if (existing != null && isResuming) {
      final resumed = existing.copyWith(
        state: NanoActionSessionState.resuming,
        reason: null,
      );
      _sessions[existing.id] = resumed;
      return resumed;
    }

    _pruneIfNeeded();
    final id = sessionId ?? 'act_${DateTime.now().millisecondsSinceEpoch}_${++_counter}';
    final record = NanoActionSessionRecord(
      id: id,
      toolName: toolName,
      origin: origin,
      arguments: Map<String, Object?>.unmodifiable(arguments),
      state: NanoActionSessionState.running,
      updatedAt: DateTime.now(),
    );
    _sessions[id] = record;
    return record;
  }

  /// Pausa la sesión en `waitingUser` preservando argumentos y origen para su reanudación.
  NanoActionSessionRecord? markWaitingUser(String id, String reason) =>
      _transition(id, NanoActionSessionState.waitingUser, reason: reason);

  /// Marca la sesión como completada con éxito.
  NanoActionSessionRecord? markCompleted(String id) =>
      _transition(id, NanoActionSessionState.completed);

  /// Marca la sesión como fallida o rechazada por política de seguridad.
  NanoActionSessionRecord? markFailed(String id, String reason) =>
      _transition(id, NanoActionSessionState.failed, reason: reason);

  NanoActionSessionRecord? _transition(
    String id,
    NanoActionSessionState next, {
    String? reason,
  }) {
    final current = _sessions[id];
    if (current == null) return null;
    final updated = current.copyWith(state: next, reason: reason);
    _sessions[id] = updated;
    return updated;
  }

  void _pruneIfNeeded() {
    if (_sessions.length < _maxRetainedSessions) return;
    final removable = _sessions.values
        .where(
          (s) =>
              s.state == NanoActionSessionState.completed ||
              s.state == NanoActionSessionState.failed,
        )
        .toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    if (removable.isNotEmpty) {
      _sessions.remove(removable.first.id);
    } else if (_sessions.isNotEmpty) {
      _sessions.remove(_sessions.keys.first);
    }
  }
}

final nanoActionSessionTrackerProvider = Provider<NanoActionSessionTracker>((ref) {
  return NanoActionSessionTracker();
});
