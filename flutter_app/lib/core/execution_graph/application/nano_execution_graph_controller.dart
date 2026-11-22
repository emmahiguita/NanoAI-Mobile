import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/nano_execution_node.dart';
import '../domain/nano_execution_edge.dart';
import '../domain/nano_execution_types.dart';
import '../domain/nano_execution_event.dart';
import 'nano_execution_bus.dart';
import 'nano_execution_graph_state.dart';

/// Controlador Riverpod que mantiene y actualiza el grafo de ejecución
/// y la secuencia temporal de eventos a partir del bus desacoplado.
class NanoExecutionGraphController extends StateNotifier<NanoExecutionGraphState> {
  NanoExecutionGraphController(this._bus) : super(const NanoExecutionGraphState()) {
    _subscription = _bus.stream.listen(_handleEvent);
  }

  final NanoExecutionBus _bus;
  StreamSubscription<NanoExecutionEvent>? _subscription;

  /// Limpia el estado actual del grafo para iniciar un nuevo seguimiento.
  void reset({String? newExecutionId}) {
    state = NanoExecutionGraphState(activeExecutionId: newExecutionId);
  }

  /// Carga un plan o grafo estático/pre-computado (por ejemplo desde NanoFlow).
  void loadPredefinedFlow({
    required String executionId,
    required List<NanoExecutionNode> initialNodes,
    required List<NanoExecutionEdge> initialEdges,
  }) {
    final nodesMap = {for (final n in initialNodes) n.id: n};
    state = state.copyWith(
      activeExecutionId: executionId,
      nodes: nodesMap,
      edges: initialEdges,
    );
  }

  void _handleEvent(NanoExecutionEvent event) {
    if (event is NanoNodeStartedEvent) {
      _onNodeStarted(event);
    } else if (event is NanoNodeCompletedEvent) {
      _onNodeCompleted(event);
    } else if (event is NanoNodeFailedEvent) {
      _onNodeFailed(event);
    } else if (event is NanoNodeWaitingApprovalEvent) {
      _onNodeWaitingApproval(event);
    } else if (event is NanoSequenceMessageEvent) {
      _onSequenceMessage(event);
    }
  }

  void _onNodeStarted(NanoNodeStartedEvent event) {
    final updatedNodes = Map<String, NanoExecutionNode>.from(state.nodes);
    final updatedEdges = List<NanoExecutionEdge>.from(state.edges);

    final node = NanoExecutionNode(
      id: event.nodeId,
      title: event.title,
      type: event.type,
      status: NanoNodeStatus.running,
      startedAt: event.timestamp,
      metadata: event.metadata,
    );
    updatedNodes[event.nodeId] = node;

    if (event.parentStepId != null && updatedNodes.containsKey(event.parentStepId)) {
      final edge = NanoExecutionEdge(from: event.parentStepId!, to: event.nodeId);
      if (!updatedEdges.contains(edge)) {
        updatedEdges.add(edge);
      }
    }

    state = state.copyWith(
      nodes: updatedNodes,
      edges: updatedEdges,
      activeExecutionId: event.executionId,
    );
  }

  void _onNodeCompleted(NanoNodeCompletedEvent event) {
    final node = state.nodes[event.nodeId];
    if (node == null) return;

    final updated = node.copyWith(
      status: NanoNodeStatus.completed,
      subtitle: event.summary,
      finishedAt: event.timestamp,
      metadata: {...node.metadata, ...event.metadata},
    );
    final updatedNodes = Map<String, NanoExecutionNode>.from(state.nodes)..[event.nodeId] = updated;
    state = state.copyWith(nodes: updatedNodes);
  }

  void _onNodeFailed(NanoNodeFailedEvent event) {
    final node = state.nodes[event.nodeId];
    if (node == null) return;

    final updated = node.copyWith(
      status: NanoNodeStatus.failed,
      subtitle: event.error,
      finishedAt: event.timestamp,
      metadata: {...node.metadata, ...event.metadata},
    );
    final updatedNodes = Map<String, NanoExecutionNode>.from(state.nodes)..[event.nodeId] = updated;
    state = state.copyWith(nodes: updatedNodes);
  }

  void _onNodeWaitingApproval(NanoNodeWaitingApprovalEvent event) {
    final node = state.nodes[event.nodeId];
    if (node == null) return;

    final updated = node.copyWith(
      status: NanoNodeStatus.waitingApproval,
      subtitle: event.actionDescription,
      metadata: {...node.metadata, ...event.metadata},
    );
    final updatedNodes = Map<String, NanoExecutionNode>.from(state.nodes)..[event.nodeId] = updated;
    state = state.copyWith(nodes: updatedNodes);
  }

  void _onSequenceMessage(NanoSequenceMessageEvent event) {
    final updatedList = List<NanoSequenceMessageEvent>.from(state.sequenceEvents)..add(event);
    state = state.copyWith(sequenceEvents: updatedList);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

/// Proveedor de Riverpod del controlador del grafo de ejecución.
final nanoExecutionGraphProvider =
    StateNotifierProvider<NanoExecutionGraphController, NanoExecutionGraphState>((ref) {
  final bus = ref.watch(nanoExecutionBusProvider);
  return NanoExecutionGraphController(bus);
});
