import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Filtros desplazables con iconos semánticos y estilo pill Material 3.
class BusinessStoreCategoryFilters extends StatelessWidget {
  const BusinessStoreCategoryFilters({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;

  /// Los iconos distinguen las categorías conocidas sin limitar las del usuario.
  static IconData _iconFor(String category) => switch (category.toLowerCase()) {
    '' => Icons.apps_rounded,
    'software y apps' || 'aplicaciones' || 'desarrollo mobile' =>
      Icons.phone_android_rounded,
    'tecnología' || 'repositorios' || 'ingeniería e ia' => Icons.memory_rounded,
    'códigos' || 'código fuente completo' => Icons.code_rounded,
    'backend y cloud' => Icons.cloud_done_rounded,
    'proyectos' || 'consultoría y despliegue' =>
      Icons.dashboard_customize_rounded,
    'servicios' => Icons.support_agent_rounded,
    'moda' => Icons.checkroom_rounded,
    'hogar' => Icons.home_outlined,
    'alimentos' => Icons.restaurant_outlined,
    'productos' => Icons.inventory_2_rounded,
    _ => Icons.sell_outlined,
  };

  /// Usa colores semánticos sin bordes oscuros para diferenciar selección en ambos temas.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        NanoSpacing.lg, NanoSpacing.xs, NanoSpacing.lg, NanoSpacing.sm,
      ),
      child: Row(
        children: [
          for (final category in ['', ...categories])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: NanoSpacing.sm),
              child: FilterChip(
                showCheckmark: false,
                shape: const StadiumBorder(),
                side: BorderSide.none,
                backgroundColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                selectedColor: scheme.primary.withValues(alpha: 0.18),
                avatar: Icon(
                  _iconFor(category),
                  size: 16,
                  color: selectedCategory == category
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                label: Text(
                  category.isEmpty ? 'Todos' : category,
                  style: TextStyle(
                    fontWeight: selectedCategory == category
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selectedCategory == category
                        ? scheme.primary
                        : scheme.onSurface,
                  ),
                ),
                selected: selectedCategory == category,
                onSelected: (_) => onCategorySelected(category),
              ),
            ),
        ],
      ),
    );
  }
}
