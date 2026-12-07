import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/nano_anchored_popover.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

/// Muestra acciones de barra con scroll y devuelve la opción elegida al dueño.
Future<T?> showBrowserActionMenu<T>({
  required BuildContext anchor,
  required String label,
  required List<({T value, String title, IconData icon, bool enabled})> items,
  T? selected,
}) => showNanoAnchoredPopover<T>(
  anchorContext: anchor,
  label: label,
  maxWidth: 272,
  maxHeight: 280,
  borderWidth: 0,
  preferBelow: true,
  builder: (context) => SingleChildScrollView(
    primary: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in items)
          ListTile(
            dense: true,
            minTileHeight: 48,
            title: Text(item.title),
            leading: Icon(item.icon, size: 18),
            trailing: item.value == selected
                ? const Icon(CupertinoIcons.check_mark, size: 17)
                : null,
            selected: item.value == selected,
            enabled: item.enabled,
            onTap: item.enabled
                ? () {
                    if (ModalRoute.of(context)?.isCurrent == true) {
                      Navigator.of(context).pop(item.value);
                    }
                  }
                : null,
          ),
      ],
    ),
  ),
);

/// Comparte el cristal sin marco entre las ventanas secundarias del navegador.
/// Adapta ancho y alto al tamaño real del viewport para evitar desbordes en modo horizontal.
Future<T?> showBrowserFloatingPanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxWidth = 440,
  double maxHeight = 480,
}) {
  final viewport = MediaQuery.sizeOf(context);
  final safeWidth = math.min(maxWidth, viewport.width * 0.94);
  final safeHeight = math.min(maxHeight, viewport.height * 0.86);
  return showNanoGlassWindow<T>(
    context: context,
    chrome: NanoWindowChrome.contentOwned,
    constraints: BoxConstraints(maxWidth: safeWidth, maxHeight: safeHeight),
    builder: (_) => Material(
      type: MaterialType.transparency,
      // Envuelve en Overlay para evitar cajas rojas "No Overlay" en tooltips y campos internos.
      child: Overlay.wrap(
        child: GlassSurface(
          width: safeWidth,
          radius: 24,
          borderWidth: 0,
          interactive: false,
          padding: const EdgeInsets.all(8),
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

/// Da un solo cierre a cada ventana y deja al título usar el ancho restante.
class BrowserFloatingHeader extends StatelessWidget {
  const BrowserFloatingHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.action,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? action;

  /// Cierra únicamente la ruta que contiene esta cabecera.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: Row(
        children: [
          if (icon case final glyph?) ...[
            Icon(glyph, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                if (subtitle case final detail?)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (action case final extra?) extra,
          IconButton(
            tooltip: 'Cerrar ventana',
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () {
              if (ModalRoute.of(context)?.isCurrent == true) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    );
  }
}
