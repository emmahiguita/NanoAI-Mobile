part of 'desktop_sheets.dart';

class _CommandsHeader extends StatelessWidget {
  const _CommandsHeader();

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.accentSky.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.bolt_rounded,
              color: colors.accentSky,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comandos & Ciberseguridad',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  'Comandos Kali Linux y herramientas de diagnóstico con ejecución en 1 tap',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            label: 'Cerrar comandos',
            button: true,
            child: IconButton(
              icon: Icon(Icons.close_rounded, color: colors.textSecondary),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommandsSearchBar extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const _CommandsSearchBar({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        onChanged: onChanged,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 13,
          fontFamily: 'Inter',
        ),
        decoration: InputDecoration(
          hintText: 'Buscar comando, nmap, htop, red, ip...',
          hintStyle: TextStyle(color: colors.textTertiary, fontSize: 12.5),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: colors.accentSky,
            size: 18,
          ),
          isDense: true,
          filled: true,
          fillColor: colors.borderSecondaryColor.withValues(alpha: 0.15),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.borderSecondaryColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.borderSecondaryColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.accentSky),
          ),
        ),
      ),
    );
  }
}
