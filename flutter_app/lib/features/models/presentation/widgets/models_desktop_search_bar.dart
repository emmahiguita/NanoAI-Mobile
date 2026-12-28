// models_desktop_search_bar.dart — Buscador siempre visible del módulo de Modelos en escritorio (< 100 líneas).
//
// QUÉ HACE:
// Permite filtrar en tiempo real por nombre, familia o formato (GGUF, LiteRT, Qwen, Llama, Ollama)
// desde la columna de control en PC sin depender de pestañas secundarias.
//
// CÓMO FUNCIONA:
// Usa un TextField ligero conectado a [controller] y [onChanged], con botón de limpieza
// reactivo mediante ValueListenableBuilder para evitar rebuilds innecesarios del árbol padre.
//
// POR QUÉ EXISTE:
// Mantiene `models_landscape_view.dart` por debajo de 200 líneas (SRP) y mejora la ergonomía PC.
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/nano_icons.dart';

/// Campo de búsqueda limpio y contrastado para el catálogo de modelos en escritorio.
class ModelsDesktopSearchBar extends StatelessWidget {
  const ModelsDesktopSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.isNotEmpty;
        return Container(
          height: 36,
          decoration: BoxDecoration(
            color: isLight
                ? scheme.surfaceContainerLowest
                : scheme.surfaceContainerHigh.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: isLight ? 0.65 : 0.35),
              width: 0.85,
            ),
          ),
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: scheme.onSurface,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              hintText: 'Buscar GGUF, Qwen, Llama, LiteRT…',
              hintStyle: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
              prefixIcon: Icon(
                NanoIcons.search,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 32),
              suffixIcon: hasText
                  ? IconButton(
                      tooltip: 'Limpiar búsqueda',
                      icon: Icon(
                        NanoIcons.closeCircle,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}
