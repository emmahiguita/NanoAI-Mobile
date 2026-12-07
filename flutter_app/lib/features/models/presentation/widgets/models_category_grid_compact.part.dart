// QUÉ HACE: Dibuja la variante compacta de las categorías de modelos.
// CÓMO FUNCIONA: Presenta filas tocables y divisores adaptados a la densidad de pantalla.
// POR QUÉ EXISTE: Mantiene el layout angosto separado de la grilla Bento de escritorio.
part of 'models_category_grid.dart';

extension _ModelsCategoryGridCompact on ModelsCategoryGrid {
  /// Construye filas compactas y calcula divisores nítidos según la densidad del dispositivo.
  Widget _buildCompactList(
    BuildContext context,
    NanoColors colors,
    List<(String, List<UnifiedModelItem>)> categories,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final divH = 1.0 / (ratio > 0 ? ratio : 1.0);
    final divColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    return Column(
      children: [
        for (var i = 0; i < categories.length; i++) ...[
          _buildCompactRow(colors, categories[i].$1, categories[i].$2),
          if (i < categories.length - 1)
            Divider(
              height: divH,
              thickness: divH,
              indent: 44,
              endIndent: 4,
              color: divColor,
            ),
        ],
      ],
    );
  }

  /// Presenta una categoría compacta y delega su selección al dueño del catálogo.
  Widget _buildCompactRow(
    NanoColors colors,
    String key,
    List<UnifiedModelItem> models,
  ) {
    final rep = models.first;
    final ready = models.where((m) => m.runtimeReady).length;
    final avail = ready == 0
        ? (key == 'local' ? 'Archivos locales' : 'Por descargar')
        : '$ready ${ready == 1 ? 'listo' : 'listos'}';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onCategorySelected(rep.categoryLabel);
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 28,
                child: Center(
                  child: Icon(
                    ModelsCategoryStyle.iconFor(key),
                    size: 20,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rep.categoryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${models.length} ${models.length == 1 ? 'modelo' : 'modelos'} · $avail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
