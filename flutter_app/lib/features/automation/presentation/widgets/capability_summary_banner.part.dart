part of 'capability_status_card.dart';

// capability_summary_banner.part.dart — Banner resumen de permisos pendientes.
//
// QUÉ HACE:
// Muestra un aviso compacto con la lista de capacidades críticas que aún requieren
// activación por parte del usuario.
//
// CÓMO FUNCIONA:
// Recibe la lista [missing] y el tema [colors] y renderiza un contenedor monocromático
// con icono informativo y texto legible.
//
// POR QUÉ EXISTE:
// Mantiene `capability_status_row.part.dart` por debajo de 200 líneas (SRP).
class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({required this.missing, required this.colors});

  final List<String> missing;
  final NanoColors colors;

  @override
  Widget build(BuildContext context) {
    final text = 'Falta activar: ${missing.join(', ')}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: NanoSpacing.md,
        vertical: NanoSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: colors.onSurface),
          const SizedBox(width: NanoSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: NanoType.label(
                colors.onSurface,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
