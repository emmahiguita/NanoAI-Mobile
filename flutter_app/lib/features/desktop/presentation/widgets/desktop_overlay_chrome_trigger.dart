import 'package:flutter/material.dart';

/// Píldora flotante compacta que permite restaurar los controles cuando el
/// modo pantalla completa los oculta automáticamente tras inactividad.
class DesktopOverlayChromeTrigger extends StatelessWidget {
  final Color accent;
  final bool isLandscape;
  final VoidCallback onTap;

  const DesktopOverlayChromeTrigger({
    super.key,
    required this.accent,
    required this.isLandscape,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isLandscape ? 12 : 14,
            vertical: isLandscape ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: accent.withValues(alpha: 0.45),
              width: 1.0,
            ),
            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 12)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Controles',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: isLandscape ? 10.5 : 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
