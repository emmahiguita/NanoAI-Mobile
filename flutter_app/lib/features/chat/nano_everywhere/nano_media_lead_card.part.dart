part of 'nano_media_sheet.dart';

// nano_media_lead_card.part.dart — Tarjeta de cabecera con miniatura y origen del medio.
//
// QUÉ HACE:
// Muestra la miniatura 16:9 del recurso principal, su título, el host de origen
// y el conteo total de formatos detectados.
//
// CÓMO FUNCIONA:
// Recibe el primer [NanoMediaResource], la URL de miniatura resuelta y el
// conteo de formatos; usa [_thumbFallback] si la imagen falla o no existe.
//
// POR QUÉ EXISTE:
// Mantiene `nano_media_sheet.dart` debajo de 200 líneas aplicando SRP.
class _NanoMediaLeadCard extends StatelessWidget {
  const _NanoMediaLeadCard({
    required this.lead,
    required this.leadThumb,
    required this.host,
    required this.totalFormats,
    required this.fallbackIcon,
  });

  final NanoMediaResource lead;
  final String? leadThumb;
  final String host;
  final int totalFormats;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final thumb = leadThumb;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 84,
              height: 52,
              child: thumb != null
                  ? Image.network(
                      thumb,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _thumbFallback(colors),
                    )
                  : _thumbFallback(colors),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lead.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$host · $totalFormats formato(s) disponibles',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Renderiza un marcador visual monocromático cuando no hay miniatura válida.
  Widget _thumbFallback(ColorScheme colors) => Container(
    color: colors.surfaceContainerHighest,
    alignment: Alignment.center,
    child: Icon(fallbackIcon, size: 22, color: colors.onSurfaceVariant),
  );
}
