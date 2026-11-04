import 'package:flutter/material.dart';

/// Presentación compartida de búsqueda; el consumidor conserva consulta y filtros.
class NanoSearchField extends StatelessWidget {
  const NanoSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.actions,
    this.compact = false,
    this.outlined = true,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final Widget? actions;
  final bool compact;
  final bool outlined;

  /// Conserva búsqueda y limpieza; el consumidor puede pedir menor densidad sin borde.
  /// Los valores por defecto preservan el aspecto de los demás formularios.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder outline(double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: outlined
          ? BorderSide(color: colors.onSurfaceVariant, width: width)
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
          fillColor: colors.surfaceContainerLow,
          prefixIcon: Icon(Icons.search_rounded, size: compact ? 18 : 20),
          prefixIconConstraints: compact
              ? const BoxConstraints(minWidth: 40, minHeight: 40)
              : null,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
              if (actions != null) actions!,
            ],
          ),
          border: outline(0.6),
          enabledBorder: outline(0.6),
          focusedBorder: outline(1.5),
          disabledBorder: outline(0.6),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: compact ? 10 : 14,
          ),
        ),
      ),
    );
  }
}
