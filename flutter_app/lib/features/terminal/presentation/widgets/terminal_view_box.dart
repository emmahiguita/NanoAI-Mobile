import 'package:flutter/material.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/terminal/terminal_core.dart';
import 'terminal_session_item.dart';
import '../../../automation/engine/execution/agent_tool_dispatcher.dart';

/// Monta la consola de cada pestaña en su primera visita. Conserva las
/// visitadas para mantener su proceso y su historial ANSI al cambiar de tab.
class TerminalViewBox extends StatefulWidget {
  final List<TerminalSessionItem> sessions;
  final int activeIndex;
  final LLMEngineClient engine;
  final FocusNode commandFocusNode;
  final TextEditingController commandController;
  final String? initialCommand;
  final int? initialSessionId;
  final bool directInput;
  final AgentToolDispatcher? toolDispatcher;
  final void Function(int id, String title) onTitleChanged;

  const TerminalViewBox({
    super.key,
    required this.sessions,
    required this.activeIndex,
    required this.engine,
    required this.commandFocusNode,
    required this.commandController,
    this.initialCommand,
    this.initialSessionId,
    this.directInput = false,
    this.toolDispatcher,
    required this.onTitleChanged,
  });

  @override
  State<TerminalViewBox> createState() => _TerminalViewBoxState();
}

class _TerminalViewBoxState extends State<TerminalViewBox> {
  final _visitedIds = <int>{};

  /// Mantiene el índice visual y la identidad del PTY separados. Las
  /// pestañas pendientes conservan su posición. La profundidad vive en el marco.
  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    final activeIndex = widget.activeIndex;
    if (sessions.isEmpty) return const SizedBox.expand();
    _visitedIds.retainAll(sessions.map((session) => session.id));
    _visitedIds.add(sessions[activeIndex].id);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        NanoSpacing.sm,
        NanoSpacing.xs,
        NanoSpacing.sm,
        NanoSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: NanoShapes.small,
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: .14),
            blurRadius: NanoSpacing.sm,
            offset: const Offset(0, NanoSpacing.xs),
          ),
          BoxShadow(
            color: scheme.surfaceContainerHighest,
            offset: const Offset(0, NanoSpacing.xs),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: NanoShapes.small,
        child: IndexedStack(
          index: activeIndex,
          children: [
            for (final (i, s) in sessions.indexed)
              if (_visitedIds.contains(s.id))
                NanoTerminal(
                  key: s.key,
                  sessionId: s.id,
                  initialCwd: s.cwd,
                  engine: widget.engine,
                  visible: i == activeIndex,
                  directInput: i == activeIndex && widget.directInput,
                  focusNode: i == activeIndex ? widget.commandFocusNode : null,
                  commandController: i == activeIndex
                      ? widget.commandController
                      : null,
                  initialCommand: s.id == widget.initialSessionId
                      ? widget.initialCommand
                      : null,
                  onTitle: (title) => widget.onTitleChanged(s.id, title),
                  toolDispatcher: widget.toolDispatcher,
                )
              else
                SizedBox.shrink(key: ValueKey(s.id)),
          ],
        ),
      ),
    );
  }
}
