import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import 'model_catalog_types.dart';
import 'models_category_style.dart';

// QUÉ: categorías completas, incluido OCR, con títulos que pueden ocupar dos líneas.
// CÓMO: calcula columnas y altura según ancho local y escala de texto del sistema.
// POR QUÉ: el catálogo también se muestra dentro de un panel horizontal estrecho.
class ModelsCategoryGrid extends StatelessWidget {
  final List<UnifiedModelItem> items;
  final ValueChanged<String> onCategorySelected;

  const ModelsCategoryGrid({
    super.key,
    required this.items,
    required this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final grouped = <String, List<UnifiedModelItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.categoryKey, () => []).add(item);
    }
    final categories = ModelsCategoryStyle.categoryOrder
        .where(grouped.containsKey)
        .map((key) => (key, grouped[key]!))
        .toList();

    if (categories.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Text(
            'Explorar por función',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: colors.onSurface,
            ),
          ),
        ),
        for (var i = 0; i < categories.length; i++) ...[
          _buildCategoryRow(context, colors, categories[i].$1, categories[i].$2),
          if (i < categories.length - 1)
            Divider(
              height: dividerThickness,
              thickness: dividerThickness,
              indent: 44,
              endIndent: 4,
              color: dividerColor,
            ),
        ],
      ],
    );
  }

  Widget _buildCategoryRow(
    BuildContext context,
    NanoColors colors,
    String key,
    List<UnifiedModelItem> models,
  ) {
    final representative = models.first;
    final connected = models.where((item) => item.runtimeReady).length;
    final availability = connected == 0
        ? (key == 'local' ? 'Archivos locales' : 'Por descargar')
        : '$connected ${connected == 1 ? 'listo' : 'listos'}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onCategorySelected(representative.categoryLabel);
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Row(
            children: [
              // Icono limpio sin caja de fondo, alineado con las filas de Inicio.
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 28,
                  child: Center(
                    child: Icon(
                      ModelsCategoryStyle.iconFor(key),
                      size: 20,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      representative.categoryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${models.length} ${models.length == 1 ? 'modelo' : 'modelos'} · $availability',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        height: 1.3,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${models.length}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: colors.onSurfaceVariant.withValues(alpha: 0.60),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
