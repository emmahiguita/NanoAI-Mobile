part of 'nano_siata_radar_sheet.dart';

extension _NanoSiataRadarSheetControls on _NanoSiataRadarSheetState {
  /// Cabecera adaptativa y monocromática del visor cartográfico con acciones PiP, Maps y recarga.
  Widget _buildHeader(BuildContext context, bool isDark, NanoColors colors) {
    final target = widget.target;
    final isPlace = target != null && !target.isWeatherMode;
    final title = isPlace ? target.label : 'Mapa Interactivo en Vivo';
    final subtitle = _locationShared
        ? 'GPS activo · Datos reales de tu ubicación'
        : (isPlace
            ? 'Explorador cartográfico · Toca para inspeccionar'
            : 'Radar de lluvia, tormentas, nubes y calidad de aire');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Icon(
            isPlace ? CupertinoIcons.map_pin_ellipse : Icons.radar_rounded,
            color: colors.onSurfaceVariant,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ventana flotante (PiP)',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.picture_in_picture_alt_rounded, size: 19),
            onPressed: _openFloatingPip,
          ),
          IconButton(
            tooltip: 'Abrir en Maps externo',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.open_in_new_rounded, size: 19),
            onPressed: () => _map.openInExternalMaps(widget.target),
          ),
          IconButton(
            tooltip: 'Actualizar ubicación y telemetría',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh_rounded, size: 19),
            onPressed: _map.reload,
          ),
        ],
      ),
    );
  }

  /// Barra de búsqueda de lugares/ciudades conectada al geocodificador del mapa.
  Widget _buildSearchBar(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
    child: SizedBox(
      height: 36,
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _submitSearch(),
        style: TextStyle(fontSize: 12.5, color: scheme.onSurface),
        decoration: InputDecoration(
          hintText: 'Buscar ciudad, dirección o lugar…',
          hintStyle: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          prefixIcon: Icon(
            CupertinoIcons.search,
            size: 15,
            color: scheme.onSurfaceVariant,
          ),
          suffixIcon: IconButton(
            tooltip: 'Buscar en mapa',
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: scheme.onSurface,
            ),
            onPressed: _submitSearch,
          ),
          filled: true,
          fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    ),
  );
}
