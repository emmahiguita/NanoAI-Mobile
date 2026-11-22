import 'package:flutter/material.dart';

/// Abre las acciones de una ficha desde su esquina, con el área táctil de Material.
class NanoCornerMenu<T> extends StatelessWidget {
  const NanoCornerMenu({
    super.key,
    required this.tooltip,
    required this.onSelected,
    required this.itemBuilder,
    this.enabled = true,
  });

  final String tooltip;
  final PopupMenuItemSelected<T> onSelected;
  final PopupMenuItemBuilder<T> itemBuilder;
  final bool enabled;

  /// Usa Material 3 [MenuAnchor] para evitar doble sábana y conservar foco y teclado.
  @override
  Widget build(BuildContext context) {
    final entries = itemBuilder(context);
    return SizedBox.square(
      dimension: kMinInteractiveDimension,
      child: MenuAnchor(
        builder: (context, controller, child) => IconButton(
          tooltip: tooltip,
          icon: const Icon(Icons.more_vert),
          onPressed: enabled
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
        ),
        menuChildren: [
          for (final entry in entries)
            if (entry is PopupMenuItem<T>)
              MenuItemButton(
                onPressed: entry.enabled && entry.value != null
                    ? () => onSelected(entry.value as T)
                    : null,
                child: entry.child ?? const SizedBox.shrink(),
              )
            else if (entry is PopupMenuDivider)
              const Divider(height: 1),
        ],
      ),
    );
  }
}

/// Coloca el menú junto al título y deja todo el ancho inferior al texto.
class NanoCornerMenuContent extends StatelessWidget {
  const NanoCornerMenuContent({
    super.key,
    required this.title,
    required this.menu,
    this.body,
  });

  final Widget title;
  final Widget menu;
  final Widget? body;

  /// Mantiene el menú arriba aunque el título ocupe varias líneas.
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 12, end: 4),
              child: title,
            ),
          ),
          menu,
        ],
      ),
      if (body case final body?) body,
    ],
  );
}
