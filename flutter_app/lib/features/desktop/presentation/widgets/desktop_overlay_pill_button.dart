import 'package:flutter/material.dart';

/// Divisor vertical translúcido entre grupos de acciones de la píldora.
class DesktopOverlayPillDivider extends StatelessWidget {
  final double height;
  const DesktopOverlayPillDivider({super.key, this.height = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      color: Colors.white.withValues(alpha: 0.16),
    );
  }
}

/// Botón circular de acción dentro de la píldora flotante del escritorio remoto.
class DesktopOverlayPillButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final Color activeColor;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  const DesktopOverlayPillButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.selected = false,
    required this.activeColor,
    this.size = 34,
    this.iconSize = 19,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: tooltip,
        button: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: selected
                  ? BoxDecoration(
                      color: activeColor.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: activeColor.withValues(alpha: 0.6),
                        width: 0.8,
                      ),
                    )
                  : null,
              child: Icon(
                icon,
                size: iconSize,
                color: selected
                    ? activeColor
                    : Colors.white.withValues(alpha: 0.88),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
