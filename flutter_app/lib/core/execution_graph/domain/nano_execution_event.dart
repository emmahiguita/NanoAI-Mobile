import 'nano_execution_types.dart';

/// Evento base para notificaciones del ciclo de vida de ejecución en Nano.
///
/// Permite al motor (NanoRuntime / AgentToolDispatcher / NanoFlowExecutor)
/// publicar trazas sin depender directamente de widgets ni de bibliotecas de grafos.
sealed class NanoExecutionEvent {
  const NanoExecutionEvent({
    required this.executionId,
    required this.timestamp,
  });

  /// Identificador único de la sesión o flujo de ejecución.
  final String executionId;

  /// Marca temporal en que ocurrió el evento.
  final DateTime timestamp;
}

/// Señala el inicio de un nodo o paso de ejecución.
class NanoNodeStartedEvent extends NanoExecutionEvent {
  const NanoNodeStartedEvent({
    required super.executionId,
    required super.timestamp,
    required this.nodeId,
    required this.title,
    required this.type,
    this.parentStepId,
    this.metadata = const {},
  });

  final String nodeId;
  final String title;
  final NanoNodeType type;
  final String? parentStepId;
  final Map<String, dynamic> metadata;
}

/// Señala que un paso ha terminado exitosamente.
class NanoNodeCompletedEvent extends NanoExecutionEvent {
  const NanoNodeCompletedEvent({
    required super.executionId,
    required super.timestamp,
    required this.nodeId,
    this.summary,
    this.metadata = const {},
  });

  final String nodeId;
  final String? summary;
  final Map<String, dynamic> metadata;
}

/// Señala que un paso ha fallado o fue abortado.
class NanoNodeFailedEvent extends NanoExecutionEvent {
  const NanoNodeFailedEvent({
    required super.executionId,
    required super.timestamp,
    required this.nodeId,
    required this.error,
    this.metadata = const {},
  });

  final String nodeId;
  final String error;
  final Map<String, dynamic> metadata;
}

/// Señala que un paso requiere aprobación humana (gobernanza de seguridad).
class NanoNodeWaitingApprovalEvent extends NanoExecutionEvent {
  const NanoNodeWaitingApprovalEvent({
    required super.executionId,
    required super.timestamp,
    required this.nodeId,
    required this.actionDescription,
    this.metadata = const {},
  });

  final String nodeId;
  final String actionDescription;
  final Map<String, dynamic> metadata;
}

/// Transmisión de mensaje o invocación entre dos participantes (estilo Sequence).
class NanoSequenceMessageEvent extends NanoExecutionEvent {
  const NanoSequenceMessageEvent({
    required super.executionId,
    required super.timestamp,
    required this.fromType,
    required this.toType,
    required this.label,
    this.detail,
    this.status = NanoNodeStatus.running,
  });

  final NanoNodeType fromType;
  final NanoNodeType toType;
  final String label;
  final String? detail;
  final NanoNodeStatus status;
}
