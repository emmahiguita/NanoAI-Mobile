import 'dart:ui';

import 'package:flutter/material.dart';

/// Botón circular flotante con halo translúcido para abrir el menú del
/// escritorio remoto (respeta `compact` en modo horizontal).
class DesktopOverlayHamburgerButton extends StatelessWidget {
  final Color accent;
  final bool compact;
  final VoidCallback onTap;

  const DesktopOverlayHamburgerButton({
    super.key,
    required this.accent,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final outerSize = compact ? 38.0 : 44.0;
    final innerSize = compact ? 30.0 : 34.0;
    final iconSize = compact ? 17.0 : 19.0;

    return Tooltip(
      message: 'Más opciones',
      child: Semantics(
        label: 'Más opciones',
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: outerSize,
            height: outerSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x66080C16),
              border: Border.all(
                color: accent.withValues(alpha: 0.28),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.18),
                  blurRadius: 14,
                  spreadRadius: 1,
                ),
                const BoxShadow(color: Colors.black54, blurRadius: 10),
              ],
            ),
            child: Center(
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    width: innerSize,
                    height: innerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xDE0E1424),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                        width: 0.8,
                      ),
                    ),
                    child: Icon(
                      Icons.menu_rounded,
                      color: Colors.white,
                      size: iconSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
