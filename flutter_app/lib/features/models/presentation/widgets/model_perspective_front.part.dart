// QUÉ: anverso limpio de tarjeta de catálogo sin iconos redundantes ni giro 3D.
// CÓMO: reutiliza estado y callbacks originales; usa Material Rounded consistente.
// POR QUÉ: reduce ruido visual y mejora el rendimiento en scroll (< 160 líneas).
part of 'model_perspective_card.dart';

extension _ModelPerspectiveFront on ModelPerspectiveCard {
  /// Expone una ficha compacta con pistas visibles para abrir detalles y foco de teclado.
  Widget _buildFront(BuildContext context, NanoColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final isNeedle = item.name.toLowerCase().contains('needle');
    final ramFit = NanoDevicePerformanceTier.instance.ramFitLabel(item.ramGb);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTapDetails,
            mouseCursor: SystemMouseCursors.click,
            hoverColor: colors.primary.withValues(alpha: 0.06),
            focusColor: colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Model3DLogoBox(item: item, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ModelTagBadge(
                                  label: item.typeTag,
                                  color: colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.company} · ${item.sizeGb.toStringAsFixed(1)} GB'
                              '${item.ramGb > 0 ? ' · ${item.ramGb.toStringAsFixed(1)} GB RAM' : ''}'
                              '${ramFit != null ? ' · $ramFit' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.purposeNarrative,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                height: 1.3,
                                color: colors.onSurfaceVariant.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                ModelCardActionButton(
                                  status: status,
                                  isActive: isActive,
                                  isLoading: isLoading,
                                  sizeGb: item.sizeGb,
                                  onUse: onUse,
                                  onDownload: onDownload,
                                  onCancel: onCancel,
                                  onUnload: onUnload,
                                ),
                                if (isNeedle) ...[
                                  const SizedBox(width: 6),
                                  TextButton.icon(
                                    icon: const Icon(CupertinoIcons.lab_flask, size: 14),
                                    label: const Text('Sandbox'),
                                    onPressed: () => NanoNeedleSandboxSheet.show(context),
                                    style: TextButton.styleFrom(
                                      foregroundColor: colors.primary,
                                      backgroundColor: colors.primary.withValues(alpha: 0.12),
                                      minimumSize: const Size(40, 36),
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      textStyle: Theme.of(context).textTheme.labelSmall,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(
                                    CupertinoIcons.chevron_right,
                                    size: 16,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Detalles de ${item.name}',
                                  onPressed: onTapDetails,
                                ),
                                if (item.installed && onDelete != null)
                                  IconButton(
                                    icon: const Icon(
                                      CupertinoIcons.trash,
                                      size: 18,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Eliminar modelo',
                                    color: Theme.of(context).colorScheme.error,
                                    onPressed: onDelete,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (item.isDownloading && item.catalog != null) ...[
                    const SizedBox(height: 8),
                    ModelDownloadProgress(model: item.catalog!),
                  ],
                ],
              ),
            ),
          ),
        ),
        Divider(
          height: dividerThickness,
          thickness: dividerThickness,
          indent: 56,
          endIndent: 4,
          color: dividerColor,
        ),
      ],
    );
  }
}
