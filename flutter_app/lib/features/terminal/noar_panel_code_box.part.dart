part of 'noar_panel.dart';

/// Bloque de código terminal de alto contraste universal (JetBrainsMono).
/// Permite copiar el comando con un toque y muestra el prompt '$'.
class _NoarCodeBox extends StatelessWidget {
  final String cmd;
  final Color accent;
  final bool isDark;
  final VoidCallback onCopy;

  const _NoarCodeBox({
    required this.cmd,
    required this.accent,
    required this.isDark,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Comando $cmd. Toca para copiar.',
      button: true,
      child: InkWell(
        onTap: onCopy,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.55 : 0.72,
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
              width: 0.8,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r'$ ',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: accent,
                  height: 1.4,
                ),
              ),
              Expanded(
                child: Text(
                  cmd,
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
