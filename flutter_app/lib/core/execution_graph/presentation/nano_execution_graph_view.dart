import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:graphview/GraphView.dart' as gv;
import '../application/nano_execution_graph_controller.dart';
import '../domain/nano_execution_node.dart';
import 'widgets/nano_execution_node_card.dart';

/// Algoritmo de layout deseado para el grafo de ejecución.
enum NanoGraphLayoutMode {
  /// Grafo dirigido estratificado verticalmente (ideal para secuencias y pipelines).
  sugiyama,

  /// Árbol jerárquico centrado / mapa mental (ideal para descomposición de metas).
  mindmap,
}

/// Widget visual que renderiza el árbol o grafo de ejecución de agentes Nano
/// utilizando [gv.GraphView] nativo embebido en un [InteractiveViewer].
///
/// Permite al usuario explorar, hacer pan y zoom en flujos complejos sin saturar
/// la UI vertical estándar del chat o de la consola.
class NanoExecutionGraphView extends ConsumerStatefulWidget {
  const NanoExecutionGraphView({
    super.key,
    this.layoutMode = NanoGraphLayoutMode.sugiyama,
    this.onNodeTap,
    this.minScale = 0.4,
    this.maxScale = 2.5,
  });

  final NanoGraphLayoutMode layoutMode;
  final ValueChanged<NanoExecutionNode>? onNodeTap;
  final double minScale;
  final double maxScale;

  @override
  ConsumerState<NanoExecutionGraphView> createState() => _NanoExecutionGraphViewState();
}

class _NanoExecutionGraphViewState extends ConsumerState<NanoExecutionGraphView> {
  final gv.Graph _graph = gv.Graph()..isTree = false;
  late gv.Algorithm _algorithm;

  @override
  void initState() {
    super.initState();
    _setupAlgorithm();
  }

  @override
  void didUpdateWidget(covariant NanoExecutionGraphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layoutMode != widget.layoutMode) {
      _setupAlgorithm();
    }
  }

  void _setupAlgorithm() {
    if (widget.layoutMode == NanoGraphLayoutMode.sugiyama) {
      final config = gv.SugiyamaConfiguration()
        ..orientation = gv.SugiyamaConfiguration.ORIENTATION_TOP_BOTTOM
        ..nodeSeparation = 24
        ..levelSeparation = 48;
      _algorithm = gv.SugiyamaAlgorithm(config);
    } else {
      final config = gv.BuchheimWalkerConfiguration()
        ..orientation = gv.BuchheimWalkerConfiguration.ORIENTATION_TOP_BOTTOM
        ..siblingSeparation = 20
        ..levelSeparation = 35;
      _algorithm = gv.MindmapAlgorithm(config, null);
    }
  }

  void _rebuildGraph(Map<String, NanoExecutionNode> nodes, List<dynamic> edges) {
    _graph.nodes.clear();
    _graph.edges.clear();

    final nodeMap = <String, gv.Node>{};
    for (final node in nodes.values) {
      final gvNode = gv.Node.Id(node.id);
      nodeMap[node.id] = gvNode;
      _graph.addNode(gvNode);
    }

    for (final edge in edges) {
      final from = nodeMap[edge.from];
      final to = nodeMap[edge.to];
      if (from != null && to != null) {
        _graph.addEdge(from, to);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(nanoExecutionGraphProvider);

    if (state.nodes.isEmpty) {
      return Center(
        child: Text(
          'No hay tareas o nodos en ejecución.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
        ),
      );
    }

    _rebuildGraph(state.nodes, state.edges);

    final edgePaint = Paint()
      ..color = Theme.of(context).colorScheme.primary.withValues(alpha: 0.35)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    return ClipRect(
      child: InteractiveViewer(
        constrained: false,
        boundaryMargin: const EdgeInsets.all(120),
        minScale: widget.minScale,
        maxScale: widget.maxScale,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: gv.GraphView(
            graph: _graph,
            algorithm: _algorithm,
            paint: edgePaint,
            builder: (gv.Node gvNode) {
              final id = gvNode.key!.value as String;
              final node = state.nodes[id];
              if (node == null) return const SizedBox.shrink();

              return NanoExecutionNodeCard(
                node: node,
                onTap: () => widget.onNodeTap?.call(node),
              );
            },
          ),
        ),
      ),
    );
  }
}
