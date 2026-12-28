part of 'chat_messages.dart';

/// Tarjeta contextual compacta y expandible para llamadas a herramientas nativas/MCP.
class ChatToolInvocationCard extends StatefulWidget {
  const ChatToolInvocationCard({
    super.key,
    required this.toolName,
    required this.rawPayload,
  });

  final String toolName;
  final String rawPayload;

  @override
  State<ChatToolInvocationCard> createState() => _ChatToolInvocationCardState();
}

class _ChatToolInvocationCardState extends State<ChatToolInvocationCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.10),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.wrench,
                    size: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Herramienta · ${widget.toolName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.88),
                      ),
                    ),
                  ),
                  Text(
                    _expanded ? 'Ocultar' : 'Detalle',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: NanoMotion.adapt(context, NanoMotionDurations.standard),
            curve: NanoMotionCurves.emphasized,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: Text(
                      widget.rawPayload,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        color: scheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Chip de sugerencia con icono vectorial real (sin emojis incrustados en texto).
class SuggestionChip extends StatelessWidget {
  const SuggestionChip({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  /// Limpia cualquier emoji o símbolo decorativo al inicio de la etiqueta.
  static String cleanLabel(String raw) => raw
      .replaceAll(
        RegExp(
          r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}✦]+',
          unicode: true,
        ),
        '',
      )
      .trim();

  /// Resuelve un icono vectorial semántico de Cupertino acorde a la acción sugerida.
  static IconData iconFor(String clean) {
    final l = clean.toLowerCase();
    if (l.contains('terminal') || l.contains('linux') || l.contains('comando') || l.contains('código')) {
      return CupertinoIcons.chevron_left_slash_chevron_right;
    }
    if (l.contains('modelo') || l.contains('ram') || l.contains('ia')) {
      return CupertinoIcons.cube_box;
    }
    if (l.contains('pestaña') || l.contains('navegador') || l.contains('sesión') || l.contains('web')) {
      return CupertinoIcons.globe;
    }
    if (l.contains('tarea') || l.contains('automatiz') || l.contains('disparador')) {
      return CupertinoIcons.bolt;
    }
    if (l.contains('log') || l.contains('solucion') || l.contains('alternativa')) {
      return CupertinoIcons.wrench;
    }
    return CupertinoIcons.arrow_turn_down_right;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clean = cleanLabel(label);
    final display = clean.isEmpty ? label : clean;
    return Semantics(
      button: true,
      label: 'Sugerencia: $display',
      child: PressableScale(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 280, minHeight: 26),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: scheme.onSurface.withValues(alpha: 0.12),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  iconFor(display),
                  size: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    display,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface.withValues(alpha: 0.88),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
