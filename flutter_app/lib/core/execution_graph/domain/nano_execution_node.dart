import 'nano_execution_types.dart';

/// Representa una entidad o paso ejecutable dentro de un grafo
/// de ejecución o un mapa de agentes en Nano.
///
/// Es inmutable para garantizar la previsibilidad en las actualizaciones
/// reactivas de Riverpod y evitar efectos secundarios en la UI.
class NanoExecutionNode {
  const NanoExecutionNode({
    required this.id,
    required this.title,
    required this.type,
    this.status = NanoNodeStatus.pending,
    this.subtitle,
    this.metadata = const {},
    this.startedAt,
    this.finishedAt,
  });

  /// Identificador único del nodo en el grafo.
  final String id;

  /// Título visible (ej. "Nanoshell ls -la", "Search Web", "Approve").
  final String title;

  /// Subtítulo opcional explicativo o resumen del resultado.
  final String? subtitle;

  /// Tipo de subsistema al que pertenece el nodo.
  final NanoNodeType type;

  /// Estado actual del nodo.
  final NanoNodeStatus status;

  /// Carga útil adicional (argumentos de herramienta, salida, logs).
  final Map<String, dynamic> metadata;

  /// Marca temporal de inicio de ejecución.
  final DateTime? startedAt;

  /// Marca temporal de finalización.
  final DateTime? finishedAt;

  /// Genera una copia inmutable modificando únicamente los campos provistos.
  NanoExecutionNode copyWith({
    String? id,
    String? title,
    String? subtitle,
    NanoNodeType? type,
    NanoNodeStatus? status,
    Map<String, dynamic>? metadata,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) {
    return NanoExecutionNode(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      type: type ?? this.type,
      status: status ?? this.status,
      metadata: metadata ?? this.metadata,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NanoExecutionNode &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          type == other.type &&
          status == other.status;

  @override
  int get hashCode => Object.hash(id, title, type, status);
}
