import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nanoai/core/execution_graph/nano_execution_graph.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

/// QUÉ HACE:
/// Ventana modal Glass para inspeccionar las trazas del agente (Secuencia y Grafo DAG).
///
/// CÓMO FUNCIONA:
/// Se despliega mediante `showNanoGlassWindow` con amplitud adaptativa para navegar el
/// grafo DAG cómodamente sin depender del anclaje del Drawer al cerrarse.
///
/// POR QUÉ:
/// Evita anclajes rotos al invocar desde el Drawer lateral y unifica el diseño modal (< 115 líneas).
class ChatExecutionTraceSheet extends StatefulWidget {
  const ChatExecutionTraceSheet({super.key});

  /// Abre el visor de trazas y grafo DAG dentro de una ventana modal Glass.
  static Future<void> show(BuildContext context) {
    return showNanoGlassWindow<void>(
      context: context,
      builder: (_) => const ChatExecutionTraceSheet(),
    );
  }

  @override
  State<ChatExecutionTraceSheet> createState() =>
      _ChatExecutionTraceSheetState();
}

class _ChatExecutionTraceSheetState extends State<ChatExecutionTraceSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respeta la altura máxima real del contenedor modal para evitar overflow
    // en modo horizontal donde `maxHeight` puede ser inferior a 360 dp.
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height * 0.72;
        final height = math.min(available, math.min(560.0, available));
        return SizedBox(
          height: height,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  tabs: const [
                    Tab(text: 'Secuencia'),
                    Tab(text: 'Grafo (DAG)'),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    const NanoAgentSequenceView(),
                    NanoExecutionGraphView(
                      onNodeTap: (node) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${node.title} · ${node.status.label}'),
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
