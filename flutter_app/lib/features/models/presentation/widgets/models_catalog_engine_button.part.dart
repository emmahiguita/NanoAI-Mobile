part of 'models_catalog_header.dart';

/// Usa la fuente y escala efectivas al decidir si el motor necesita otra línea.
double _headerTextWidth(BuildContext context, TextSpan text) =>
    TextPainter.computeWidth(
      text: text,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    ).ceilToDouble();

/// Selector flexible. El nombre completo del motor sigue disponible en el tooltip.
class _ModelsEngineButton extends StatelessWidget {
  const _ModelsEngineButton({
    required this.label,
    required this.remote,
    required this.onTap,
  });

  final String label;
  final bool remote;
  final VoidCallback onTap;

  static const _padding = EdgeInsets.symmetric(horizontal: 9, vertical: 4);
  static const _border = .8;
  static const _leading = 13.0;
  static const _trailing = 12.0;
  static const _leadingGap = 4.0;
  static const _trailingGap = 2.0;
  static const _labelStyle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  /// Incluye texto, iconos, bordes y márgenes para coincidir con el layout.
  static double minimumWidth(BuildContext context, String label) =>
      _headerTextWidth(context, TextSpan(text: label, style: _labelStyle)) +
      _padding.horizontal +
      2 * _border +
      _leading +
      _trailing +
      _leadingGap +
      _trailingGap;

  /// Limita solo el texto cuando la cabecera comparte espacio con el drawer.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);
    final localIcon = isDesktop
        ? CupertinoIcons.desktopcomputer
        : CupertinoIcons.device_phone_portrait;
    return Tooltip(
      message: 'Cambiar motor de inferencia. Motor actual: $label',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: _padding,
            decoration: BoxDecoration(
              color: colors.surfaceVariant.withValues(alpha: 0.48),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.35),
                width: _border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: remote ? colors.accent : colors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  remote ? CupertinoIcons.cloud : localIcon,
                  size: _leading,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: _leadingGap),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _labelStyle.copyWith(color: colors.onSurface),
                  ),
                ),
                const SizedBox(width: _trailingGap),
                Icon(
                  CupertinoIcons.chevron_down,
                  size: _trailing,
                  color: colors.accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
