// models_top_nav_tabs.dart — Pestañas superiores de navegación del módulo de modelos.
// QUÉ HACE: Renderiza la botonera de 4 pestañas: Explorar, Instalados, Favoritos y Descargas.
// CÓMO FUNCIONA: Micro-cápsulas estilizadas con iconos táctiles y animación de selección Material Expressive.
// POR QUÉ: Permite navegación directa y rápida en teléfonos móviles sin saturar la pantalla (< 150 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import 'model_catalog_surface.dart';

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
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: ModelsCatalogTab.values.map((tab) {
          final isSelected = activeTab == tab;
          final countBadge = _getBadgeCount(tab);
          final selectedColor = tab == ModelsCatalogTab.favoritos
              ? colors.error
              : colors.accent;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: countBadge > 0 ? '${tab.label} ($countBadge)' : tab.label,
              child: InkWell(
                onTap: () => onTabSelected(tab),
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? selectedColor.withValues(alpha: 0.12)
                        : modelCatalogSurface(context).withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(
                        alpha: isSelected ? 0.35 : 0.25,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelected ? tab.selectedIcon : tab.unselectedIcon,
                        size: 15,
                        color: isSelected
                            ? selectedColor
                            : colors.onSurfaceVariant,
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
                          color: (isSelected && tab != ModelsCatalogTab.favoritos)
                              ? selectedColor
                              : colors.onSurface,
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
                            color: isSelected
                                ? selectedColor.withValues(alpha: 0.20)
                                : colors.onSurface.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$countBadge',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? selectedColor
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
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
