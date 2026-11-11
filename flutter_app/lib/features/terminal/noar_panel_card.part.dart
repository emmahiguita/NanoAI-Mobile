part of 'noar_panel.dart';

/// Tarjeta visual para un comando de Noar Library con botones de acción y descripción.
class _NoarCommandCard extends StatefulWidget {
  final Map<String, dynamic> cmd;
  final String tagLabel;
  final bool isHistory;
  final bool isDark;
  final Color accent;
  final VoidCallback onCopy;
  final VoidCallback onUse;

  const _NoarCommandCard({
    required this.cmd,
    required this.tagLabel,
    required this.isHistory,
    required this.isDark,
    required this.accent,
    required this.onCopy,
    required this.onUse,
  });

  @override
  State<_NoarCommandCard> createState() => _NoarCommandCardState();
}

class _NoarCommandCardState extends State<_NoarCommandCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cmd = widget.cmd['cmd'] as String? ?? '';
    final desc = widget.cmd['desc'] as String? ?? '';
    final isDark = widget.isDark;
    final accent = widget.accent;

    final cardBg = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.white.withValues(alpha: 0.75);
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFCBD5E1).withValues(alpha: 0.65);
    final descColor = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 11, 11, 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder, width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      widget.tagLabel.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  if (widget.isHistory) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.history_rounded,
                      size: 14,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    tooltip: 'Copiar comando',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                    onPressed: widget.onCopy,
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    label: 'Ejecutar comando',
                    button: true,
                    child: GestureDetector(
                      onTap: widget.onUse,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: isDark ? 0.32 : 0.22),
                            width: 0.8,
                          ),
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          size: 19,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _NoarCodeBox(
                cmd: cmd,
                accent: accent,
                isDark: isDark,
                onCopy: widget.onCopy,
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Text(
                    desc,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: descColor,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
