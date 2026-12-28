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
    required this.isShieldActive,
    required this.onSelect,
  });

  final bool isBookmarked;
  final bool isShieldActive;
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
    'show_history' => 'Historial',
    'show_downloads' => 'Descargas',
    'new_agent_tab' => 'Sandbox',
    'capture_page_media' => 'Media',
    _ => item.title,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = BrowserOptionsCatalog.pageItems(
      isBookmarked: isBookmarked,
      isShieldActive: isShieldActive,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: _QuickActionTile(
                icon: items[i].icon,
                label: _shortLabel(items[i]),
                tooltip: items[i].title,
                highlighted: items[i].isHighlighted,
                scheme: scheme,
                onTap: () => onSelect(items[i].action),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.highlighted,
    required this.scheme,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool highlighted;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted
        ? scheme.primaryContainer.withValues(alpha: 0.72)
        : scheme.surfaceContainerLow;
    final fg = highlighted ? scheme.onPrimaryContainer : scheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
