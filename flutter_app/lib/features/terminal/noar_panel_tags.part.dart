part of 'noar_panel.dart';

/// Mapa de categorías y etiquetas amigables para filtrar comandos en Noar Panel.
const Map<String, String> _noarTags = {
  'all': 'Todo',
  'bot': 'Bots & IA',
  'monitor': 'Diagnóstico',
  'remote': 'Red / Servidores',
  'pkgs': 'Paquetes',
  'fs': 'Archivos',
  'shell': 'Shell',
};

String _noarTagLabel(String? tag) => _noarTags[tag] ?? (tag ?? 'General');

/// Barra de selección de categoría con chips horizontales y respuesta táctil.
class _NoarTagSelector extends StatelessWidget {
  final String activeTag;
  final bool isDark;
  final Color accent;
  final ValueChanged<String> onSelectTag;

  const _NoarTagSelector({
    required this.activeTag,
    required this.isDark,
    required this.accent,
    required this.onSelectTag,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: _noarTags.entries.map((e) {
          final active = activeTag == e.key;
          final activeBg = isDark
              ? accent.withValues(alpha: 0.20)
              : accent.withValues(alpha: 0.15);
          final inactiveBg = isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.04);
          final activeBorder = accent.withValues(alpha: isDark ? 0.40 : 0.30);
          final inactiveBorder = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.07);
          final activeText = accent;
          final inactiveText = isDark
              ? const Color(0xFF94A3B8)
              : const Color(0xFF475569);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: active,
              label: 'Categoría ${e.value}',
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelectTag(e.key);
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: active ? activeBg : inactiveBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? activeBorder : inactiveBorder,
                      width: 0.8,
                    ),
                    boxShadow: null,
                  ),
                  child: Center(
                    child: Text(
                      e.value,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        letterSpacing: 0.2,
                        color: active ? activeText : inactiveText,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
