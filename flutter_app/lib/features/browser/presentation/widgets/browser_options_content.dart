// browser_options_content.dart — Menú interactivo Material 3 Expressive de opciones de Nano Browser.
//
// QUÉ HACE:
// Organiza la identidad de cuenta, la cuadrícula de acciones rápidas y las secciones agrupadas
// de Visualización y Privacidad con jerarquía visual clara y estados activos visibles.
//
// CÓMO FUNCIONA:
// - Delega los 8 accesos directos a `_BrowserOptionsQuickGrid` y cada fila a `_BrowserOptionRowTile`.
// - Envuelve cada sección en una tarjeta tonal redondeada (`surfaceContainerLow`, radio 20)
//   resaltando modos activos (`isHighlighted`) con insignia `primaryContainer` y píldora `Activo`.
//
// POR QUÉ EXISTE:
// Garantiza escaneabilidad, contraste WCAG y legibilidad profesional en modo claro/oscuro (< 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_system_web_session.dart';
import 'browser_options_items.dart';

part 'browser_options_quick_grid.part.dart';
part 'browser_options_row_tile.part.dart';

class BrowserOptionsContent extends StatelessWidget {
  const BrowserOptionsContent({
    super.key,
    required this.tab,
    required this.isBookmarked,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.isDataSaver,
    this.isMusicMode = false,
    this.isShieldActive = true,
    required this.externalAppModeLabel,
    required this.onAction,
  });

  final BrowserTabModel tab;
  final bool isBookmarked, isDesktopMode, isDarkModeWeb, isDataSaver, isMusicMode, isShieldActive;
  final String externalAppModeLabel;
  final ValueChanged<String> onAction;

  static const Set<String> _statefulToggleActions = {
    'toggle_music_mode',
    'toggle_desktop_mode',
    'toggle_dark_web',
    'toggle_data_saver',
  };

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(tab.url);
    final isYt = uri != null && BrowserSystemWebSession.isYouTube(uri);
    final display = _buildSectionCard(
      context,
      'Vista y ahorro',
      BrowserOptionsCatalog.displayItems(
        tab: tab,
        isDesktopMode: isDesktopMode,
        isDarkModeWeb: isDarkModeWeb,
        isMusicMode: isMusicMode,
        isDataSaver: isDataSaver,
      ),
    );
    final advanced = _buildAdvancedSection(
      context,
      BrowserOptionsCatalog.dataItems(
        externalAppModeLabel: externalAppModeLabel,
        isYouTube: isYt,
        isDarkModeWeb: isDarkModeWeb,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BrowserOptionsQuickGrid(
          isBookmarked: isBookmarked,
          isShieldActive: isShieldActive,
          onSelect: _select,
        ),
        display,
        const SizedBox(height: 6),
        advanced,
      ],
    );
  }

  /// Agrupa solo 4 utilidades secundarias en 1 fila desplegable compacta.
  Widget _buildAdvancedSection(
    BuildContext context,
    List<BrowserOptionItemDef> items,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          dense: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          leading: Icon(CupertinoIcons.slider_horizontal_3, size: 17, color: scheme.onSurfaceVariant),
          title: Text(
            'Herramientas',
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          children: _buildRows(scheme, items),
        ),
      ),
    );
  }

  List<Widget> _buildRows(ColorScheme scheme, List<BrowserOptionItemDef> items) => [
    for (var i = 0; i < items.length; i++) ...[
      _BrowserOptionRowTile(
        item: items[i],
        isActiveToggle:
            items[i].isHighlighted && _statefulToggleActions.contains(items[i].action),
        onTap: () => _select(items[i].action),
      ),
      if (i < items.length - 1)
        Divider(
          height: 1,
          indent: 58,
          endIndent: 12,
          color: scheme.outlineVariant.withValues(alpha: 0.25),
        ),
    ],
  ];

  /// Envía la acción seleccionada al despachador con confirmación háptica sutil.
  void _select(String action) {
    HapticFeedback.selectionClick();
    onAction(action);
  }

  /// Construye una tarjeta tonal Material 3 Expressive por sección funcional.
  Widget _buildSectionCard(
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
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
          child: Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
        ),
        Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: _buildRows(scheme, items)),
        ),
      ],
    );
  }
}
