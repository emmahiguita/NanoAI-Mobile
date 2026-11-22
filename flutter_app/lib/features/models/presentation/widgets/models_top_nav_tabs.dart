// models_top_nav_tabs.dart — Pestañas superiores de navegación del módulo de modelos.
// QUÉ HACE: Renderiza la botonera de 4 pestañas: Explorar, Instalados, Favoritos y Descargas.
// CÓMO FUNCIONA: Usa [NanoLiquidButtonSurface] para aplicar profundidad 3D de relleno
//   universal (igual que Mensajería) en cápsulas activas e inactivas sin bordes de color.
// POR QUÉ: Garantiza coherencia visual ejecutiva 3D en todo Nano Mobile (< 150 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';

/// Pestaña activa del módulo de modelos.
enum ModelsCatalogTab {
  explorar('Explorar', NanoIcons.explore, NanoIcons.exploreFilled),
  instalados('Instalados', NanoIcons.models, NanoIcons.modelsFilled),
  favoritos('Favoritos', NanoIcons.favorite, NanoIcons.favoriteFilled),
  descargas('Descargas', NanoIcons.download, NanoIcons.sdCard);

  final String label;
  final IconData unselectedIcon;
  final IconData selectedIcon;
  const ModelsCatalogTab(this.label, this.unselectedIcon, this.selectedIcon);
}

class ModelsTopNavTabs extends StatelessWidget {
  final ModelsCatalogTab activeTab;
  final ValueChanged<ModelsCatalogTab> onTabSelected;
  final int installedCount;
  final int favoritesCount;
  final int downloadsCount;

  const ModelsTopNavTabs({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
    this.installedCount = 0,
    this.favoritesCount = 0,
    this.downloadsCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeFg = NanoPaletteBrightness.buttonForeground(
      colors.primary,
      isDark,
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: ModelsCatalogTab.values.map((tab) {
          final isSelected = activeTab == tab;
          final countBadge = _getBadgeCount(tab);
          final fg = isSelected ? activeFg : colors.onSurface;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: countBadge > 0 ? '${tab.label} ($countBadge)' : tab.label,
              child: NanoLiquidButtonSurface(
                colors: colors,
                isDark: isDark,
                radius: 999,
                filled: isSelected,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => onTabSelected(tab),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSelected ? tab.selectedIcon : tab.unselectedIcon,
                            size: 15,
                            color: fg,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            tab.label,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: fg,
                            ),
                          ),
                          if (countBadge > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5.5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: fg.withValues(
                                  alpha: isSelected ? 0.22 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$countBadge',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                              ),
                            ),
                          ],
                        ],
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

  int _getBadgeCount(ModelsCatalogTab tab) => switch (tab) {
    ModelsCatalogTab.instalados => installedCount,
    ModelsCatalogTab.favoritos => favoritesCount,
    ModelsCatalogTab.descargas => downloadsCount,
    _ => 0,
  };
}
