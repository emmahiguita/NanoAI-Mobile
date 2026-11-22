// QUÉ: Contenido interactivo del menú desplegable de opciones del navegador Nano.
// CÓMO: Agrupa identidad de cuenta, interruptores rápidos (modo oscuro, escritorio, ahorro) y catálogo.
// POR QUÉ: Desacopla la vista de opciones del contenedor popover garantizando fluidez (< 170 líneas).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_account_identity.dart';
import 'browser_options_items.dart';

class BrowserOptionsContent extends StatelessWidget {
  const BrowserOptionsContent({
    super.key,
    required this.tab,
    required this.isBookmarked,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.isDataSaver,
    required this.externalAppModeLabel,
    required this.onAction,
  });

  final BrowserTabModel tab;
  final bool isBookmarked, isDesktopMode, isDarkModeWeb, isDataSaver;
  final String externalAppModeLabel;
  final ValueChanged<String> onAction;

  /// Deja las acciones rápidas y el zoom al comienzo del menú compacto.
  @override
  Widget build(BuildContext context) {
    final display = _group(
      context,
      'Visualización',
      BrowserOptionsCatalog.displayItems(
        tab: tab,
        isDesktopMode: isDesktopMode,
        isDarkModeWeb: isDarkModeWeb,
      ),
    );
    final privacy = _group(
      context,
      'Navegación y privacidad',
      BrowserOptionsCatalog.dataItems(
        externalAppModeLabel: externalAppModeLabel,
        isDataSaver: isDataSaver,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrowserAccountIdentity(
          onOpenProfile: () => _select('open_nano_account'),
        ),
        _quickActions(context),
        display,
        privacy,
      ],
    );
  }

  /// Envía la acción seleccionada por el menú con una sola respuesta háptica.
  void _select(String action) {
    HapticFeedback.selectionClick();
    onAction(action);
  }

  /// Reparte accesos en dos filas cuando las etiquetas necesitan más ancho.
  Widget _quickActions(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scheme = Theme.of(context).colorScheme;
      final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
      const gap = 4.0;
      final columns = constraints.maxWidth >= 280 * scale ? 4 : 2;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in BrowserOptionsCatalog.pageItems(
            isBookmarked: isBookmarked,
          ))
            SizedBox(
              width: width,
              child: TextButton(
                onPressed: () => _select(item.action),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 2,
                  ),
                  // Iconos y textos monocromáticos legibles sin colores saturados.
                  foregroundColor: scheme.onSurface,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.icon, size: 20, color: scheme.onSurface),
                    const SizedBox(height: 3),
                    Text(
                      switch (item.action) {
                        'toggle_bookmark' =>
                          isBookmarked ? 'Guardado' : 'Favorito',
                        'find_in_page' => 'Buscar',
                        'share' => 'Compartir',
                        'show_privacy_shield' => 'Escudos',
                        _ => item.title,
                      },
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: item.isHighlighted
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  /// Mantiene títulos y estados legibles con el tema y la escala del sistema.
  Widget _group(
    BuildContext context,
    String title,
    List<BrowserOptionItemDef> items,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final item in items) ...[
          ListTile(
            dense: true,
            minTileHeight: 48,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            minLeadingWidth: 20,
            leading: Icon(
              item.icon,
              size: 19,
              color: scheme.onSurface,
            ),
            title: Text(
              item.title,
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: item.subtitle == null
                ? null
                : Text(
                    item.subtitle!,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
            onTap: () => _select(item.action),
          ),
          if (item != items.last) const Divider(height: 1, indent: 44),
        ],
      ],
    );
  }
}
