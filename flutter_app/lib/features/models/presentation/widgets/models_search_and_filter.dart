// models_search_and_filter.dart — Barra de búsqueda y selector de filtros estilo Liquid Glass.
// QUÉ HACE: Búsqueda reactiva de modelos y filtros horizontales por familia y origen.
// CÓMO FUNCIONA: Campo de texto encapsulado en cristal translúcido con icono Cupertino y clear táctil.
// POR QUÉ: Diseño iOS profesional, sin bordes pesados de Material y tipografía Inter (< 130 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/nano_icons.dart';
import 'model_action_components.dart';

class ModelsSearchAndFilter extends StatelessWidget {
  const ModelsSearchAndFilter({
    super.key,
    required this.controller,
    required this.activeFilter,
    required this.onFilterChanged,
    this.onSearchChanged,
    this.isCompact = false,
    this.showFilters = true,
    this.onClose,
  });

  final TextEditingController controller;
  final String activeFilter;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String>? onSearchChanged;
  final bool isCompact;
  final bool showFilters;
  final VoidCallback? onClose;

  static const filterOptions = [
    'Todos',
    'Qwen',
    'Gemma',
    'Granite',
    'Liquid AI',
    'DeepSeek',
    'SD / Local',
  ];

  @override
  Widget build(BuildContext context) {
    if (!showFilters) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final option in filterOptions)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IosSegmentPill(
                label: option,
                icon: _iconForFilter(option),
                selected: activeFilter == option,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onFilterChanged(option);
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Asigna un icono semantico a cada chip de familia/origen del catalogo.
  static IconData _iconForFilter(String option) => switch (option) {
    'Todos' => NanoIcons.grid,
    'Qwen' => NanoIcons.sparkles,
    'Gemma' => NanoIcons.diamond,
    'Granite' => NanoIcons.layers,
    'Liquid AI' => NanoIcons.drop,
    'DeepSeek' => NanoIcons.brain,
    'SD / Local' => NanoIcons.storage,
    _ => NanoIcons.filter,
  };
}
