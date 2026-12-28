// models_search_and_filter.dart — Barra de búsqueda y selector de filtros estilo Liquid Glass.
// QUÉ HACE: Búsqueda reactiva de modelos y filtros horizontales por familia y origen.
// CÓMO FUNCIONA: Campo de texto encapsulado en cristal translúcido con icono Cupertino y clear táctil.
// POR QUÉ: Diseño iOS profesional, sin bordes pesados de Material y tipografía Inter (< 130 líneas).
library;

import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import 'model_action_components.dart';
import 'model_catalog_surface.dart';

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

  /// En vistas compactas envuelve las familias; siempre mantiene búsqueda directa por nombre.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    const iosOptions = ['Todos', 'Qwen', 'Llama', 'SD / Local'];
    final options = Platform.isIOS ? iosOptions : filterOptions;

    final searchBox = Container(
      height: 40,
      decoration: BoxDecoration(
        color: modelCatalogSurface(context).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Icon(NanoIcons.search, size: 17, color: colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onChanged: onSearchChanged,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: colors.onSurface,
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: 'Buscar modelo por nombre…',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: colors.onSurfaceVariant,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, _) {
              if (value.text.isEmpty) return const SizedBox(width: 8);
              return IconButton(
                tooltip: 'Limpiar búsqueda',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                icon: Icon(
                  NanoIcons.closeCircle,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                onPressed: () {
                  controller.clear();
                  onSearchChanged?.call('');
                },
              );
            },
          ),
        ],
      ),
    );

    if (!showFilters) return searchBox;

    final pills = options.map((option) {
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
    final filterStrip = isCompact
        ? Wrap(spacing: 6, runSpacing: 6, children: pills)
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (final pill in pills)
                  Padding(padding: const EdgeInsets.only(right: 6), child: pill),
              ],
            ),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [searchBox, const SizedBox(height: 8), filterStrip],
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
    'Llama' => NanoIcons.brain,
    'SD / Local' => NanoIcons.storage,
    _ => NanoIcons.filter,
  };
}
