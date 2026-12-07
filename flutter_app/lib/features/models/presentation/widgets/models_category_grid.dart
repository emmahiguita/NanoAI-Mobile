/// QUÉ HACE: Grilla adaptativa de categorías de modelos (lista limpia en móvil, tarjetas cristal en PC).
/// CÓMO FUNCIONA: Conmuta entre filas con divisores (< 480 px) y tarjetas multi-columna con hover en escritorio.
/// POR QUÉ: Aprovecha monitores PC sin apretar columnas y conserva la ergonomía móvil (< 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_motion.dart';
import 'model_catalog_types.dart';
import 'models_category_style.dart';

part 'models_desktop_category_card.part.dart';
part 'models_category_grid_compact.part.dart';

class ModelsCategoryGrid extends StatelessWidget {
  final List<UnifiedModelItem> items;
  final ValueChanged<String> onCategorySelected;

  const ModelsCategoryGrid({
    super.key,
    required this.items,
    required this.onCategorySelected,
  });

  /// Ajusta la densidad Bento al ancho útil para conservar tarjetas legibles en PC.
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 460;
        final cols = constraints.maxWidth >= 1280
            ? 4
            : (constraints.maxWidth >= 640 ? 3 : 2);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: 2, bottom: wide ? 8 : 4),
              child: Text(
                'Explorar por función',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: wide ? 13.5 : 13,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: colors.onSurface,
                ),
              ),
            ),
            if (wide)
              _buildDesktopGrid(
                context,
                colors,
                categories,
                cols,
                constraints.maxWidth,
              )
            else
              _buildCompactList(context, colors, categories),
          ],
        );
      },
    );
  }

  Widget _buildDesktopGrid(
    BuildContext context,
    NanoColors colors,
    List<(String, List<UnifiedModelItem>)> categories,
    int cols,
    double totalWidth,
  ) {
    const gap = 9.0;
    final cardWidth = (totalWidth - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final (key, models) in categories)
          SizedBox(
            width: cardWidth,
            child: _DesktopCategoryCard(
              categoryKey: key,
              models: models,
              colors: colors,
              onTap: () {
                HapticFeedback.selectionClick();
                onCategorySelected(models.first.categoryLabel);
              },
            ),
          ),
      ],
    );
  }
}
