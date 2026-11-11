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
            color: isDark ? Colors.black.withValues(alpha: 0.35) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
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
                  color: isDark ? Colors.white38 : Colors.black38,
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
                    color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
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
