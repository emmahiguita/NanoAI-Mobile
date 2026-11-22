part of 'capability_status_card.dart';

// capability_status_row.part.dart — Filas y banner de estado de permisos sin bordes de color.
//
// QUÉ HACE:
// Renderiza cada fila de capacidad ([_CapRow]) y el banner resumen ([_SummaryBanner])
// con iconografía monocromática ejecutiva y chips de estado sin bordes de color.
//
// CÓMO FUNCIONA:
// Evalúa [CapabilityAvailability] para distinguir estados activos, pendientes de
// habilitación por el usuario o no disponibles, adaptándose a anchos compactos.
//
// POR QUÉ:
// Separa la presentación de filas del contenedor de estado (< 200 líneas, SRP).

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

class _CapRow extends StatelessWidget {
  const _CapRow({
    required this.label,
    required this.description,
    required this.icon,
    required this.availability,
    required this.colors,
    this.onActivate,
  });

  final String label;
  final String description;
  final IconData icon;
  final CapabilityAvailability? availability;
  final NanoColors colors;
  final VoidCallback? onActivate;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final avail = availability;
    final (color: chipColor, label: chipLabel, icon: chipIcon) = _chip(
      avail,
      colors,
    );
    final actionable =
        onActivate != null && avail != null && _requiresAction(avail);
    final status = InkWell(
      onTap: actionable ? onActivate : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: (visual.isDark ? Colors.white : Colors.black)
              .withValues(alpha: actionable ? 0.12 : 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(chipIcon, size: 13, color: chipColor),
            const SizedBox(width: 4),
            Text(
              chipLabel,
              style: NanoType.label(
                chipColor,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 290;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (visual.isDark ? Colors.white : Colors.black)
                      .withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: visual.text),
              ),
              const SizedBox(width: NanoSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: visual.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(width: NanoSpacing.sm),
                          status,
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      softWrap: true,
                      style: TextStyle(
                        color: visual.textMuted,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                    if (compact) ...[
                      const SizedBox(height: 6),
                      Align(alignment: Alignment.centerRight, child: status),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  ({Color color, String label, IconData icon}) _chip(
    CapabilityAvailability? a,
    NanoColors colors,
  ) {
    if (a == null) {
      return (
        color: colors.onSurfaceVariant,
        label: 'Comprobando…',
        icon: Icons.more_horiz_rounded,
      );
    }
    if (a.isAvailable) {
      return (
        color: colors.onSurface,
        label: 'Activado',
        icon: Icons.check_circle_rounded,
      );
    }
    if (_requiresAction(a)) {
      return (
        color: colors.onSurface,
        label: 'Activar',
        icon: Icons.add_circle_outline_rounded,
      );
    }
    return (
      color: colors.onSurfaceVariant,
      label: 'No disponible',
      icon: Icons.block_rounded,
    );
  }

  bool _requiresAction(CapabilityAvailability a) =>
      a.state == CapabilityAvailabilityKind.requiresAccessibility ||
      a.state == CapabilityAvailabilityKind.requiresNotificationAccess ||
      a.state == CapabilityAvailabilityKind.requiresUserEnablement;
}
