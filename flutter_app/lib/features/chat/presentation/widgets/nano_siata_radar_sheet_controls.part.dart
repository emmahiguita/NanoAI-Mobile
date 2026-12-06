part of 'nano_siata_radar_sheet.dart';

extension _NanoSiataRadarSheetControls on _NanoSiataRadarSheetState {
  /// Cabecera adaptativa y monocromática del visor cartográfico con acciones PiP, Maps y recarga.
  Widget _buildHeader(BuildContext context, bool isDark, NanoColors colors) {
    final target = widget.target;
    final isPlace = target != null && !target.isWeatherMode;
    final title = isPlace ? target.label : 'Clima y Radar';
    final subtitle = defaultTargetPlatform == TargetPlatform.windows
        ? (_locationShared
              ? 'Ubicación de Windows · Fuentes meteorológicas'
              : 'Mapa y fuentes meteorológicas')
        : _locationShared
        ? 'GPS · clima actual'
        : (isPlace
              ? 'Explorador satelital · Toca para inspeccionar'
              : '© Google · Esri · OSM');

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 5, 4, 3),
      child: Row(
        children: [
          Icon(
            isPlace ? CupertinoIcons.map_pin_ellipse : Icons.radar_rounded,
            color: colors.onSurfaceVariant,
            size: 18,
          ),
          const SizedBox(width: 7),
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
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          _hdrBtn(
            tooltip: _searchOpen ? 'Ocultar buscador' : 'Buscar lugar',
            icon: _searchOpen ? Icons.search_off_rounded : CupertinoIcons.search,
            onPressed: _toggleSearch,
          ),
          _hdrBtn(
            tooltip: 'Ventana flotante (PiP)',
            icon: Icons.picture_in_picture_alt_rounded,
            onPressed: _openFloatingPip,
          ),
          _hdrBtn(
            tooltip: 'Animación oficial SIATA (radar/nowcast)',
            icon: Icons.movie_rounded,
            onPressed: () => NanoSiataAnimationDialog.show(context),
          ),
          _hdrBtn(
            tooltip: 'Abrir en Maps externo',
            icon: Icons.open_in_new_rounded,
            onPressed: () => _map.openInExternalMaps(widget.target),
          ),
          _hdrBtn(
            tooltip: defaultTargetPlatform == TargetPlatform.windows
                ? 'Actualizar datos del mapa'
                : 'Actualizar ubicación y telemetría',
            icon: Icons.refresh_rounded,
            onPressed: _map.reload,
          ),
          _hdrBtn(
            tooltip: 'Cerrar',
            icon: Icons.close_rounded,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  /// Botón compacto de cabecera (32 dp reales sin padding extra de Material 3).
  Widget _hdrBtn({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const Size(32, 32),
      fixedSize: const Size(32, 32),
      padding: EdgeInsets.zero,
    ),
    icon: Icon(icon, size: 17),
    onPressed: onPressed,
  );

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
          hintText: defaultTargetPlatform == TargetPlatform.windows
              ? 'Buscar localidad o coordenadas…'
              : 'Buscar ciudad, lugar o coordenadas…',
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
