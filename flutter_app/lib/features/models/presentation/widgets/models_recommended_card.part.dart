// models_recommended_card.part.dart — Tarjeta compacta M3 de modelo recomendado.
// QUÉ HACE: Renderiza un modelo ligero apto para la RAM real con badge de estado y acción 1-toque.
// CÓMO FUNCIONA: Usa `NanoIcons` y un pill semántico de alto contraste cuando el modelo está Activo.
// POR QUÉ EXISTE: Separa la tarjeta de `models_recommended_strip.dart` para cumplir < 200L (SRP).
part of 'models_recommended_strip.dart';

class _RecommendedCard extends StatelessWidget {
  const _RecommendedCard({
    required this.item,
    required this.isActive,
    required this.maxRamGb,
    required this.onTap,
    required this.onAction,
  });

  final UnifiedModelItem item;
  final bool isActive;
  final double maxRamGb;
  final VoidCallback onTap;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final scheme = Theme.of(context).colorScheme;
    final model = item.catalog!;
    final fitLabel = item.ramGb <= maxRamGb * 0.7 ? 'Rápido' : 'Ajustado';
    final btnLabel = model.isDownloading
        ? '${(model.progress * 100).round()}%'
        : model.installed
        ? 'Usar'
        : 'Descargar';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 204,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: modelCatalogSurface(context).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: (isActive ? colors.accent : colors.outlineVariant)
                .withValues(alpha: isActive ? 0.65 : 0.35),
            width: isActive ? 1.1 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${item.sizeGb.toStringAsFixed(2)} GB · ~${item.ramGb.toStringAsFixed(1)} GB RAM · $fitLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                color: colors.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Text(
                  model.quant,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(NanoIcons.checkCircleFilled, size: 13, color: scheme.onPrimaryContainer),
                        const SizedBox(width: 4),
                        Text(
                          'Activo',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      model.installed ? NanoIcons.play : NanoIcons.download,
                      size: 13,
                    ),
                    label: Text(btnLabel, style: const TextStyle(fontSize: 11)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
