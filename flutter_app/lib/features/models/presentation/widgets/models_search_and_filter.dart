// models_search_and_filter.dart — Barra de búsqueda y selector de filtros estilo Liquid Glass.
// QUÉ HACE: Búsqueda reactiva de modelos y filtros horizontales por familia y origen.
// CÓMO FUNCIONA: Campo de texto encapsulado en cristal translúcido con icono Cupertino y clear táctil.
// POR QUÉ: Diseño iOS profesional, sin bordes pesados de Material y tipografía Inter (< 130 líneas).
library;

import 'dart:io' show Platform;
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
  /// Presenta las familias en varias filas dentro de la columna compacta de escritorio.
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

  /// En vistas compactas envuelve las familias para que ninguna quede fuera del panel.
  @override
  Widget build(BuildContext context) {
    if (!showFilters) return const SizedBox.shrink();

    final pills = filterOptions.map((option) {
      final label = Platform.isIOS && option == 'SD / Local'
          ? 'Archivos / Local'
          : option;
      return IosSegmentPill(
        label: label,
        icon: _iconForFilter(option),
        selected: activeFilter == option,
        onTap: () {
          HapticFeedback.selectionClick();
          onFilterChanged(option);
        },
      );
    }).toList();
    if (isCompact) {
      return Wrap(spacing: 6, runSpacing: 6, children: pills);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final pill in pills)
            Padding(padding: const EdgeInsets.only(right: 6), child: pill),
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
