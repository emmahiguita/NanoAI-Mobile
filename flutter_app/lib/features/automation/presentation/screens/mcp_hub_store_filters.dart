part of 'mcp_skills_hub_screen.dart';

/// Presentación MCP: store filters; no ejecuta herramientas.
extension _McpHubStoreFilters on _McpSkillsHubScreenState {
  /// Comparte el buscador sin duplicar marcos; conserva filtros locales del catálogo.
  Widget _buildStoreFilters(AutomationVisualPalette visual) => Column(
    children: [
      McpHubSearchField(
        controller: _searchController,
        hint: 'Buscar conectores',
        onChanged: (value) => _update(() => _storeSearchQuery = value),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final cat in McpStoreCategory.values.where(
            (category) =>
                category == McpStoreCategory.all ||
                McpStoreCatalog.defaultItems.any(
                  (item) => item.category == category,
                ),
          ))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                side: BorderSide.none,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: _selectedStoreCategory == cat,
                label: Text(
                  switch (cat) {
                    McpStoreCategory.all => 'Todos',
                    McpStoreCategory.system => 'Sistema',
                    McpStoreCategory.developer => 'Desarrollo',
                    McpStoreCategory.search => 'Búsqueda Web',
                    McpStoreCategory.cloudAi => 'Cloud & IA',
                    McpStoreCategory.productivity => 'Productividad',
                  },
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: _selectedStoreCategory == cat
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: _selectedStoreCategory == cat
                        ? visual.onAccent
                        : visual.text,
                  ),
                ),
                selectedColor: visual.accent,
                backgroundColor: visual.cardStart,
                onSelected: (_) => _update(() => _selectedStoreCategory = cat),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ],
  );
}
