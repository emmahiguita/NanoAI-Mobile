import '../domain/nano_execution_node.dart';
import '../domain/nano_execution_edge.dart';
import '../domain/nano_execution_event.dart';

/// Estado inmutable que representa el grafo actual y el historial secuencial
/// de ejecuciones de agentes.
class NanoExecutionGraphState {
  const NanoExecutionGraphState({
    this.nodes = const {},
    this.edges = const [],
    this.sequenceEvents = const [],
    this.activeExecutionId,
  });

  /// Nodos indexados por identificador único.
  final Map<String, NanoExecutionNode> nodes;

  /// Aristas de conexión causal entre nodos.
  final List<NanoExecutionEdge> edges;

  /// Historial de eventos secuenciales para visualizaciones tipo Agent Sequence.
  final List<NanoSequenceMessageEvent> sequenceEvents;

  /// Identificador de la ejecución que se está rastreando actualmente.
  final String? activeExecutionId;

  /// Retorna la lista ordenada de nodos para iteración sencilla.
  List<NanoExecutionNode> get nodeList => nodes.values.toList();

  /// Determina si hay alguna ejecución activa actualmente.
  bool get hasActiveTasks => nodes.values.any(
        (n) => n.status.name == 'running' || n.status.name == 'waitingApproval',
      );

  NanoExecutionGraphState copyWith({
    Map<String, NanoExecutionNode>? nodes,
    List<NanoExecutionEdge>? edges,
    List<NanoSequenceMessageEvent>? sequenceEvents,
    String? activeExecutionId,
  }) {
    return NanoExecutionGraphState(
      nodes: nodes ?? this.nodes,
      edges: edges ?? this.edges,
      sequenceEvents: sequenceEvents ?? this.sequenceEvents,
      activeExecutionId: activeExecutionId ?? this.activeExecutionId,
    );
  }
}
