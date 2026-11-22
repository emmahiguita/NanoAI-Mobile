part of 'nano_contact_picker_sheet.dart';

/// Encabezado y buscador contextual para NanoContactPickerSheet.
///
/// QUÉ HACE:
/// - Presenta título, subtítulo, botón de cerrar, contador de selección y toggle 'Todos'.
/// - Incluye el campo de búsqueda rápida con limpieza automática de texto.
///
/// POR QUÉ:
/// - Mantiene el control de entrada y botones de lote aislados (< 130 líneas).
class _NanoContactPickerHeader extends StatelessWidget {
  final NanoSharePayload payload;
  final TextEditingController searchController;
  final String searchQuery;
  final int selectedCount;
  final int totalCount;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;
  final VoidCallback onToggleSelectAll;

  const _NanoContactPickerHeader({
    required this.payload,
    required this.searchController,
    required this.searchQuery,
    required this.selectedCount,
    required this.totalCount,
    required this.onQueryChanged,
    required this.onClearQuery,
    required this.onToggleSelectAll,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final allSelected = totalCount > 0 && selectedCount >= totalCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                child: Icon(
                  Icons.share_rounded,
                  size: 16,
                  color: isDark ? Colors.white70 : colors.onSurface,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Compartir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      payload.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (totalCount > 0)
                TextButton(
                  onPressed: onToggleSelectAll,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    allSelected ? 'Limpiar' : 'Todos ($totalCount)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : colors.onSurface,
                    ),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: onQueryChanged,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Buscar por nombre o número...',
              hintStyle: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.black38),
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 16),
                      onPressed: onClearQuery,
                    )
                  : null,
              filled: true,
              fillColor: isDark ? const Color(0x301E293B) : const Color(0xFFF1F5F9),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
