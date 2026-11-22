import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/execution_graph/nano_execution_graph.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../../core/widgets/nano_section.dart';

/// Sección de inspección visual en vivo de grafos y secuencias de ejecución.
///
/// Muestra únicamente trazas reales emitidas por `nanoExecutionBusProvider`
/// (sin simulaciones sintéticas) y permite alternar entre grafo Sugiyama/Mindmap
/// y timeline secuencial, además de limpiar el grafo actual.
class ExecutionGraphSection extends ConsumerStatefulWidget {
  const ExecutionGraphSection({super.key});

  @override
  ConsumerState<ExecutionGraphSection> createState() =>
      _ExecutionGraphSectionState();
}

class _ExecutionGraphSectionState extends ConsumerState<ExecutionGraphSection> {
  bool _showSequenceView = false;
  NanoGraphLayoutMode _layoutMode = NanoGraphLayoutMode.sugiyama;

  void _clearGraph() {
    ref.read(nanoExecutionGraphProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = NanoThemeExtension.of(context).colors;
    final graphState = ref.watch(nanoExecutionGraphProvider);
    final hasNodes = graphState.nodes.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SectionHeader(
                'Grafo y Secuencia de Ejecución',
                Icons.schema_outlined,
                colors: colors,
              ),
            ),
            IconButton(
              tooltip: _showSequenceView ? 'Ver Grafo' : 'Ver Secuencia',
              icon: Icon(
                _showSequenceView
                    ? Icons.account_tree_outlined
                    : Icons.view_timeline_outlined,
                size: 20,
              ),
              onPressed: () =>
                  setState(() => _showSequenceView = !_showSequenceView),
            ),
            if (!_showSequenceView)
              IconButton(
                tooltip: _layoutMode == NanoGraphLayoutMode.sugiyama
                    ? 'Modo Mindmap'
                    : 'Modo Sugiyama',
                icon: Icon(
                  _layoutMode == NanoGraphLayoutMode.sugiyama
                      ? Icons.bubble_chart_outlined
                      : Icons.schema_outlined,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _layoutMode = _layoutMode == NanoGraphLayoutMode.sugiyama
                        ? NanoGraphLayoutMode.mindmap
                        : NanoGraphLayoutMode.sugiyama;
                  });
                },
              ),
            if (hasNodes)
              IconButton(
                tooltip: 'Limpiar grafo',
                icon: const Icon(Icons.clear_all_rounded, size: 20),
                onPressed: _clearGraph,
              ),
          ],
        ),
        GlassSurface(
          radius: 20,
          blur: 18,
          height: 320,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned.fill(
                child: hasNodes
                    ? (_showSequenceView
                          ? const NanoAgentSequenceView()
                          : NanoExecutionGraphView(
                              layoutMode: _layoutMode,
                              onNodeTap: (node) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${node.title}: ${node.status.label}',
                                    ),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                            ))
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'Sin ejecución activa en el grafo.\n'
                            'Inicia una automatización real para inspeccionar sus pasos.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
              ),
              if (hasNodes)
                Positioned(
                  bottom: 8,
                  right: 12,
                  child: GlassSurface(
                    radius: 8,
                    blur: 10,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      '${graphState.nodes.length} nodos · '
                      '${_showSequenceView ? "Secuencia" : _layoutMode.name.toUpperCase()}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
