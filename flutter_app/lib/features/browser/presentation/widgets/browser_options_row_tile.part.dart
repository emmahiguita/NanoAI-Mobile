// browser_options_row_tile.part.dart — Fila tonal Material 3 Expressive del menú del navegador.
//
// QUÉ HACE:
// Renderiza cada opción de sección con insignia de icono redondeada (`34×34`), título legible,
// subtítulo de hasta 2 líneas y píldora `Activo` para modos con estado real (`isHighlighted`).
//
// CÓMO FUNCIONA:
// Consume exclusivamente tokens del `ColorScheme` activo (`primaryContainer`, `surfaceContainerHigh`,
// `onSurface`, `onSurfaceVariant`) garantizando contraste WCAG en modo claro y oscuro.
//
// POR QUÉ EXISTE:
// Separa la presentación atómica de filas de `browser_options_content.dart` (< 199 líneas, SRP).

part of 'browser_options_content.dart';

/// Fila interactiva Material 3 Expressive para una opción del navegador.
class _BrowserOptionRowTile extends StatelessWidget {
  const _BrowserOptionRowTile({
    required this.item,
    required this.isActiveToggle,
    required this.onTap,
  });

  final BrowserOptionItemDef item;
  final bool isActiveToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = item.isHighlighted;
    final badgeBg = active
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final badgeFg = active
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: Icon(item.icon, size: 18, color: badgeFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (item.subtitle != null) ...[
                    const SizedBox(height: 1.5),
                    Text(
                      item.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.25,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isActiveToggle)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Activo',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              )
            else
              Icon(
                CupertinoIcons.chevron_forward,
                size: 14,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
          ],
        ),
      ),
    );
  }
}
