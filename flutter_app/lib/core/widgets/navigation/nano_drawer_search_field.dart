// nano_drawer_search_field.dart — Buscador del menú lateral con limpieza rápida y NanoIcons.
// QUÉ HACE: Filtra accesos del menú lateral y permite navegar al confirmar búsqueda.
// CÓMO FUNCIONA: Mantiene un [TextEditingController] con `dispose()` determinista y
//   `ValueListenableBuilder` para mostrar botón de limpieza reactivo sobre [GlassSurface].
// POR QUÉ EXISTE: Aporta UX completa (limpieza en 1 toque y contraste M3) en < 80 líneas.
library;

import 'package:flutter/material.dart';
import '../../theme/nano_icons.dart';
import '../glass_surface.dart';

/// Filtro local del menú con limpieza rápida y envío directo al confirmar.
class NanoDrawerSearchField extends StatefulWidget {
  const NanoDrawerSearchField({
    super.key,
    required this.onChanged,
    this.onSubmitted,
  });

  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<NanoDrawerSearchField> createState() => _NanoDrawerSearchFieldState();
}

class _NanoDrawerSearchFieldState extends State<NanoDrawerSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassSurface(
      borderWidth: 0,
      radius: 22,
      depth: 0.2,
      interactive: false,
      padding: EdgeInsets.zero,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) => TextField(
          controller: _controller,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 13, color: scheme.onSurface),
          decoration: InputDecoration(
            hintText: 'Buscar o navegar en Nano…',
            hintStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            prefixIcon: Icon(NanoIcons.search, size: 18, color: scheme.onSurfaceVariant),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    icon: Icon(NanoIcons.closeCircle, size: 17, color: scheme.onSurfaceVariant),
                    onPressed: () {
                      _controller.clear();
                      widget.onChanged('');
                    },
                  ),
            isDense: true,
            filled: false,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}
