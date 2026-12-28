// nano_search_field.dart — Barra de búsqueda canónica Material 3 + NanoIcons.
//
// QUÉ HACE:
// Provee un único campo de búsqueda reutilizable con icono de lupa, botón reactivo de limpieza,
// borde de foco M3 (`colorScheme.primary`) y densidad configurable.
//
// CÓMO FUNCIONA:
// Observa [controller] con `ValueListenableBuilder` para evitar rebuilds del árbol padre,
// usa `NanoIcons` (`CupertinoIcons`) y tokens adaptativos de `Theme.of(context).colorScheme`.
//
// POR QUÉ EXISTE:
// Elimina barras de búsqueda duplicadas con estilos rotos aplicando DRY/SOLID y M3 (< 90L).
library;

import 'package:flutter/material.dart';
import '../theme/nano_icons.dart';

/// Presentación compartida Material 3 de búsqueda; el consumidor conserva consulta y filtros.
class NanoSearchField extends StatelessWidget {
  const NanoSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.actions,
    this.compact = false,
    this.outlined = true,
    this.radius = 14,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final Widget? actions;
  final bool compact;
  final bool outlined;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: outlined
          ? BorderSide(color: color, width: width)
          : BorderSide.none,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        style: TextStyle(color: colors.onSurface, fontSize: 13.5),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          filled: true,
          isDense: compact,
          fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.48),
          prefixIcon: Icon(
            NanoIcons.search,
            size: compact ? 17 : 19,
            color: colors.onSurfaceVariant,
          ),
          prefixIconConstraints: compact
              ? const BoxConstraints(minWidth: 38, minHeight: 38)
              : null,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: Icon(NanoIcons.closeCircle, size: 17, color: colors.onSurfaceVariant),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
              if (actions != null) actions!,
            ],
          ),
          border: outline(colors.outlineVariant, 0.8),
          enabledBorder: outline(colors.outlineVariant, 0.8),
          focusedBorder: outline(colors.primary, 1.4),
          disabledBorder: outline(colors.outlineVariant.withValues(alpha: 0.4), 0.8),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: compact ? 10 : 13,
          ),
        ),
      ),
    );
  }
}
