// nano_personal_page_header.part.dart — Cabecera Liquid Glass de Nano Personal.
part of 'nano_personal_screen.dart';

/// Reserva la fila de navegación a la marca y mantiene las pestañas desplazables.
class _PersonalPageHeader extends StatelessWidget {
  const _PersonalPageHeader({
    required this.compact,
    required this.isActive,
    required this.usesWhatsAppWeb,
  });

  final bool compact;
  final bool isActive;
  final bool usesWhatsAppWeb;

  /// Reduce la cabecera sin quitar el acceso Atrás ni comprimir las pestañas.
  @override
  Widget build(BuildContext context) {
    final p = NanoPersonalLiquidPalette.of(context);
    if (!compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NanoDrawerHeader(child: _LiquidPersonalTopBar(palette: p)),
            NanoPersonalHeader(
              isActive: isActive,
              usesWhatsAppWeb: usesWhatsAppWeb,
            ),
          ],
        ),
      );
    }

    return NanoDrawerHeader(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Atrás',
              icon: Icon(Icons.arrow_back_rounded, size: 20, color: p.primaryText),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Nano Personal',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: p.primaryText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra superior Liquid Glass que conserva la acción Atrás y el logotipo NANO AI.
class _LiquidPersonalTopBar extends StatelessWidget {
  const _LiquidPersonalTopBar({required this.palette});
  final NanoPersonalLiquidPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Semantics(
            label: 'Atrás',
            button: true,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back_rounded, size: 23, color: palette.primaryText),
            ),
          ),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'Inter',
                color: palette.primaryText,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
              children: [
                const TextSpan(text: 'NANO '),
                TextSpan(text: 'AI', style: TextStyle(color: palette.primaryViolet)),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Simular mensaje',
            visualDensity: VisualDensity.compact,
            onPressed: () => showNanoPersonalSandbox(context),
            icon: Icon(Icons.science_outlined, size: 21, color: palette.primaryViolet),
          ),
        ],
      ),
    );
  }
}
