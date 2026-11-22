import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../glass_surface.dart';

/// Filtro local del menú con envío directo a búsqueda/navegación al confirmar.
class NanoDrawerSearchField extends StatelessWidget {
  const NanoDrawerSearchField({
    super.key,
    required this.onChanged,
    this.onSubmitted,
  });

  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Entrega el texto al menú y permite despachar navegación al pulsar buscar.
  @override
  Widget build(BuildContext context) => GlassSurface(
    borderWidth: 0,
    radius: 22,
    depth: 0.2,
    interactive: false,
    padding: EdgeInsets.zero,
    child: TextField(
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      style: TextStyle(
        fontSize: 13,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration: const InputDecoration(
        hintText: 'Buscar o navegar en Nano…',
        prefixIcon: Icon(CupertinoIcons.search, size: 20),
        isDense: true,
        filled: false,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    ),
  );
}
