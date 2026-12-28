import 'package:flutter/material.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:nanoai/features/terminal/terminal_core.dart';
import 'terminal_session_item.dart';
import '../../../automation/engine/execution/agent_tool_dispatcher.dart';

/// Monta la consola de cada pestaña en su primera visita. Conserva las
/// visitadas para mantener su proceso y su historial ANSI al cambiar de tab.
class TerminalViewBox extends StatefulWidget {
  final List<TerminalSessionItem> sessions;
  final int activeIndex;
  final LLMEngineClient engine;
  final Future<bool> Function()? ensureEngineReady;
  final String? engineModelLabel;
  final FocusNode commandFocusNode;
  final TextEditingController commandController;
  final String? initialCommand;
  final int? initialSessionId;
  final bool directInput;
  final bool visible;
  final AgentToolDispatcher? toolDispatcher;
  final Future<void> Function()? ensureMcpReady;
  final Future<String> Function(String query)? skillContextSource;
  final void Function(int id, String title) onTitleChanged;
  final ValueChanged<bool>? onActivePtyChanged;

  const TerminalViewBox({
    super.key,
    required this.sessions,
    required this.activeIndex,
    required this.engine,
    this.ensureEngineReady,
    this.engineModelLabel,
    required this.commandFocusNode,
    required this.commandController,
    this.initialCommand,
    this.initialSessionId,
    this.directInput = false,
    this.visible = true,
    this.toolDispatcher,
    this.ensureMcpReady,
    this.skillContextSource,
    required this.onTitleChanged,
    this.onActivePtyChanged,
  });

  @override
  State<TerminalViewBox> createState() => _TerminalViewBoxState();
}

class _TerminalViewBoxState extends State<TerminalViewBox> {
  final _visitedIds = <int>{};

  /// Mantiene el índice visual y la identidad del PTY separados. Las
  /// pestañas pendientes conservan su posición. Una vista oculta pausa el PTY.
  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    final activeIndex = widget.activeIndex;
    if (sessions.isEmpty) return const SizedBox.expand();
    _visitedIds.retainAll(sessions.map((session) => session.id));
    _visitedIds.add(sessions[activeIndex].id);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.65),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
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
                  ensureEngineReady: widget.ensureEngineReady,
                  engineModelLabel: widget.engineModelLabel,
                  visible: widget.visible && i == activeIndex,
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
                  ensureMcpReady: widget.ensureMcpReady,
                  skillContextSource: widget.skillContextSource,
                  onPtyChanged: i == activeIndex
                      ? widget.onActivePtyChanged
                      : null,
                )
              else
                SizedBox.shrink(key: ValueKey(s.id)),
          ],
        ),
      ),
    );
  }
}
