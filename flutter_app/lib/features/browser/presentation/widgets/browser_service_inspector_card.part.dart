// browser_service_inspector_card.part.dart — Filas de Red, Cascada y Detalle HTTP/cURL.
//
// QUÉ HACE:
// Renderiza cada fila de la tabla de red estilo Chrome DevTools (estado, método, ruta,
// iniciador, tamaño, tiempo y barra visual Waterfall) y el inspector detallado de petición.
//
// CÓMO FUNCIONA:
// Calcula la proporción temporal sobre la línea de tiempo de la pestaña y permite inspeccionar
// cabeceras reales, payload, preview de respuesta y copiar como comando `curl`.
//
// POR QUÉ EXISTE:
// Ofrece visibilidad profesional completa sin simulaciones (< 199 líneas).

part of 'browser_service_inspector_sheet.dart';

class _NetworkWaterfallRow extends StatelessWidget {
  const _NetworkWaterfallRow({
    required this.resource,
    required this.isSelected,
    required this.isTracker,
    required this.timelineMaxMs,
    required this.onTap,
  });

  final BrowserInspectedResource resource;
  final bool isSelected;
  final bool isTracker;
  final int timelineMaxMs;
  final VoidCallback onTap;

  Color _statusColor(ColorScheme scheme) {
    if (resource.isBlocked || resource.status >= 500) return scheme.error;
    if (resource.status >= 400 || isTracker) return const Color(0xFFF59E0B);
    if (resource.isPending) return const Color(0xFF38BDF8);
    if (resource.status == 101) return const Color(0xFF818CF8);
    return const Color(0xFF10B981);
  }

  static String _fmtBytes(int b) {
    if (b <= 0) return '—';
    if (b < 1024) return '${b}B';
    if (b < 1048576) return '${(b / 1024).toStringAsFixed(1)}KB';
    return '${(b / 1048576).toStringAsFixed(2)}MB';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badgeColor = _statusColor(scheme);
    final maxT = timelineMaxMs <= 0 ? 1000 : timelineMaxMs;
    final startFrac = (resource.startOffsetMs / maxT).clamp(0.0, 0.92);
    final durFrac = (resource.durationMs / maxT).clamp(0.04, 1.0 - startFrac);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? scheme.primaryContainer.withValues(alpha: 0.35)
              : null,
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
              width: 0.6,
            ),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: badgeColor.withValues(alpha: 0.55), width: 0.8),
              ),
              alignment: Alignment.center,
              child: Text(
                resource.statusBadge,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    resource.path + (resource.query.isEmpty ? '' : '?${resource.query}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    '${resource.method.isEmpty ? "GET" : resource.method} · ${resource.host} · ${resource.initiator}'
                    '${resource.blockedReason.isNotEmpty ? ' · ${resource.blockedReason}' : ''}'
                    '${isTracker && !resource.isBlocked ? ' · Tracker' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Inter', fontSize: 10, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 50,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _fmtBytes(resource.transferBytes),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    resource.isPending ? '...' : '${resource.durationMs}ms',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 9.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 34,
              height: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment(-1.0 + (startFrac * 2.0), 0),
                  widthFactor: durFrac,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
