part of 'nano_desktop_nav_rail.dart';

/// Muestra la herramienta seleccionada como una tarjeta de arrastre legible.
Widget _buildDesktopRailDragFeedback(
  NanoColors colors,
  _DesktopRailEntry entry,
) => Material(
  type: MaterialType.transparency,
  child: Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: colors.surfaceVariant.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: colors.accent.withValues(alpha: 0.65)),
    ),
    child: Icon(entry.activeIcon, size: 18, color: colors.accent),
  ),
);
