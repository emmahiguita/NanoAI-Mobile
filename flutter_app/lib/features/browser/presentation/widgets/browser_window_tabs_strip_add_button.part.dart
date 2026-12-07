part of 'browser_window_tabs_strip.dart';

/// Mantiene el botón Nueva pestaña compacto con un área de activación cómoda.
Widget _buildBrowserAddButton({
  required BuildContext context,
  required bool isDark,
  required bool isLandscape,
  required double touchSize,
  required VoidCallback onAddTab,
}) {
  final size = isLandscape ? 26.0 : 32.0;
  final fillAlpha = isDark ? 0.08 : 0.05;
  final borderAlpha = isDark ? 0.10 : 0.06;
  final baseColor = isDark ? Colors.white : Colors.black;
  final icon = Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: baseColor.withValues(alpha: fillAlpha),
      shape: BoxShape.circle,
      border: Border.all(
        color: baseColor.withValues(alpha: borderAlpha),
        width: 0.8,
      ),
    ),
    child: Icon(
      CupertinoIcons.plus,
      size: isLandscape ? 13 : 16,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );
  return Tooltip(
    message: 'Nueva pestaña',
    child: SizedBox.square(
      dimension: touchSize,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.lightImpact();
            onAddTab();
          },
          child: Center(child: icon),
        ),
      ),
    ),
  );
}
