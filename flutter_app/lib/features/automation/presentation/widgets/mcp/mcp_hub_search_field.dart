import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

/// Búsqueda compacta del hub: cristal compartido sin contornos de formulario.
/// El consumidor conserva la consulta y decide cómo filtrar el catálogo local.
class McpHubSearchField extends StatelessWidget {
  const McpHubSearchField({
    super.key,
    this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Presenta el texto sin reducir su escala y conserva el foco del TextField.
  /// No ejecuta búsquedas remotas, herramientas ni cambios de configuración.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlassSurface(
      radius: 20,
      borderWidth: 0,
      depth: 0,
      interactive: false,
      padding: EdgeInsets.zero,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        onSubmitted: (value) {
          FocusScope.of(context).unfocus();
          onSubmitted?.call(value);
        },
        style: TextStyle(fontSize: 13, color: colors.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
          isDense: true,
          filled: false,
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
        ),
      ),
    );
  }
}
