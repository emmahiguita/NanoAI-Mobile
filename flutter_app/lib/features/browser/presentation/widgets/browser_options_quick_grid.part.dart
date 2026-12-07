// browser_options_quick_grid.part.dart — Cuadrícula rápida Material 3 Expressive de acciones de página.
//
// QUÉ HACE:
// Renderiza los 8 accesos directos de página (`Favorito`, `Buscar`, `Compartir`, `PDF`, `Reabrir`,
// `Escudos`, `Privada`, `Sandbox IA`) en tarjetas tonales uniformes con etiquetas concisas que
// nunca se desbordan en pantallas compactas de ~411 dp (ej. Samsung Galaxy A30s).
//
// CÓMO FUNCIONA:
// Adapta automáticamente 4 columnas en vertical y 2 columnas con texto grande (`textScaler`),
// aplicando superficie `primaryContainer` cuando una acción está activa (`isHighlighted`).
//
// POR QUÉ EXISTE:
// Mantiene `browser_options_content.dart` modular (< 199 líneas, SRP) y garantiza legibilidad M3E.

part of 'browser_options_content.dart';

/// Cuadrícula tonal de acciones rápidas para el menú del navegador.
class _BrowserOptionsQuickGrid extends StatelessWidget {
  const _BrowserOptionsQuickGrid({
    required this.isBookmarked,
    required this.onSelect,
  });

  final bool isBookmarked;
  final ValueChanged<String> onSelect;

  /// Abreviatura legible en 1 línea para cada acceso rápido de la cuadrícula.
  String _shortLabel(BrowserOptionItemDef item) => switch (item.action) {
    'toggle_bookmark' => isBookmarked ? 'Guardado' : 'Favorito',
    'find_in_page' => 'Buscar',
    'share' => 'Compartir',
    'print_pdf' => 'PDF',
    'reopen_closed_tab' => 'Reabrir',
    'show_privacy_shield' => 'Escudos',
    'new_private_tab' => 'Privada',
    'new_agent_tab' => 'Sandbox',
    'capture_page_media' => 'Media',
    _ => item.title,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scheme = Theme.of(context).colorScheme;
      final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
      const gap = 6.0;
      final columns = constraints.maxWidth >= 260 * scale ? 4 : 2;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      final items = BrowserOptionsCatalog.pageItems(isBookmarked: isBookmarked);

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              _QuickActionTile(
                width: width,
                icon: item.icon,
                label: _shortLabel(item),
                tooltip: item.title,
                highlighted: item.isHighlighted,
                scheme: scheme,
                onTap: () => onSelect(item.action),
              ),
          ],
        ),
      );
    },
  );
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.width,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.highlighted,
    required this.scheme,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String tooltip;
  final bool highlighted;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted
        ? scheme.primaryContainer
        : scheme.surfaceContainerLow;
    final fg = highlighted ? scheme.onPrimaryContainer : scheme.onSurface;
    final border = highlighted
        ? scheme.primary.withValues(alpha: 0.32)
        : scheme.outlineVariant.withValues(alpha: 0.35);

    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: width,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: border, width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 19, color: fg),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
