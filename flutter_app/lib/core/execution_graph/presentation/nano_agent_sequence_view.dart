import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../application/nano_execution_graph_controller.dart';
import '../domain/nano_execution_types.dart';
import 'widgets/nano_sequence_step_tile.dart';

/// Implementación nativa en Flutter de la experiencia UX de "Agent Sequence".
///
/// Presenta los actores involucrados (Usuario, Agente, Terminal, Browser, MCP)
/// y el timeline cronológico de invocaciones, respuestas y aprobaciones pendientes.
class NanoAgentSequenceView extends ConsumerWidget {
  const NanoAgentSequenceView({
    super.key,
    this.padding = const EdgeInsets.all(12),
  });

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(nanoExecutionGraphProvider);
    final theme = Theme.of(context);

    if (state.sequenceEvents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.timeline_rounded,
                size: 32,
                color: theme.colorScheme.primary.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 8),
              Text(
                'Sin secuencia de eventos activa',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final participants = <NanoNodeType>{};
    for (final e in state.sequenceEvents) {
      participants.add(e.fromType);
      participants.add(e.toType);
    }

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Barra superior de participantes
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: participants.map((p) {
                final color = p.accentColor;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GlassSurface(
                    radius: 12,
                    blur: 10,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    tint: color.withValues(alpha: 0.10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(p.iconData, size: 13, color: color),
                        const SizedBox(width: 5),
                        Text(
                          p.displayName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          // Lista cronológica de pasos
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: state.sequenceEvents.length,
              itemBuilder: (context, index) {
                final event = state.sequenceEvents[index];
                return NanoSequenceStepTile(event: event);
              },
            ),
          ),
        ],
      ),
    );
  }
}
