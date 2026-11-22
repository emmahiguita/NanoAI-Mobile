// nano_liquid_button_surface.dart — Superficie universal con profundidad 3D de relleno.
//
// QUÉ HACE:
// Centraliza la profundidad táctil 3D de relleno (gradiente vertical iluminado arriba
// y profundo abajo, brillo especular superior sutil, sombra de contacto limpia y
// escala táctil al presionar) para botones y chips en toda la aplicación.
//
// CÓMO FUNCIONA:
// Soporta modo relleno principal (`filled: true`, acento calibrado de `colors.primary`)
// y modo superficie neutra 3D (`filled: false`, para chips inactivos y OutlinedButton),
// sin bordes de color y con optimización GPU para dispositivos de gama baja/media.
//
// POR QUÉ:
// Unifica la estética 3D táctil de Mensajería, Modelos, Chat, Herramientas y Ajustes
// de forma universal mediante `AppTheme` y los widgets de chips/botones (< 150 líneas).
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import '../performance/nano_device_performance_tier.dart';
import '../theme/design_tokens.dart';
import '../theme/nano_motion.dart';

class NanoLiquidButtonSurface extends StatelessWidget {
  const NanoLiquidButtonSurface({
    super.key,
    required this.colors,
    required this.isDark,
    required this.child,
    this.radius = 14,
    this.disabled = false,
    this.pressed = false,
    this.filled = true,
    this.accentOverride,
  });

  final NanoColors colors;
  final bool isDark;
  final Widget child;
  final double radius;
  final bool disabled;
  final bool pressed;
  final bool filled;
  final Color? accentOverride;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final borderRadius = BorderRadius.circular(radius);

    late final Color topColor;
    late final Color bottomColor;
    late final Color shadowTint;

    if (filled) {
      final accent = NanoPaletteBrightness.buttonAccent(
        accentOverride ?? colors.primary,
        isDark,
      );
      topColor = Color.lerp(accent, Colors.white, isDark ? 0.12 : 0.08)!
          .withValues(alpha: isDark ? 0.90 : 0.96);
      bottomColor = Color.lerp(accent, Colors.black, isDark ? 0.22 : 0.12)!
          .withValues(alpha: isDark ? 0.96 : 0.99);
      shadowTint = accent;
    } else {
      final base = isDark ? colors.surfaceVariant : colors.backgroundElevated;
      topColor = Color.lerp(base, Colors.white, isDark ? 0.09 : 0.45)!
          .withValues(alpha: isDark ? 0.88 : 0.96);
      bottomColor = Color.lerp(base, Colors.black, isDark ? 0.22 : 0.06)!
          .withValues(alpha: isDark ? 0.92 : 0.96);
      shadowTint = Colors.black;
    }

    final buttonBody = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, bottomColor],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.28, 0.85, 1.0],
            colors: [
              Colors.white.withValues(
                alpha: filled ? (isDark ? 0.18 : 0.22) : (isDark ? 0.08 : 0.30),
              ),
              Colors.white.withValues(alpha: filled ? 0.04 : 0.02),
              Colors.transparent,
              Colors.black.withValues(
                alpha: filled ? (isDark ? 0.16 : 0.08) : (isDark ? 0.14 : 0.05),
              ),
            ],
          ),
        ),
        child: child,
      ),
    );

    return AnimatedScale(
      scale: (!reduced && !disabled && pressed)
          ? NanoPressResponse.scaleDown
          : 1.0,
      duration: reduced ? Duration.zero : NanoMotionDurations.press,
      curve: NanoMotionCurves.press,
      child: Opacity(
        opacity: disabled ? 0.50 : 1.0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: disabled
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: filled
                            ? (isDark ? 0.32 : 0.14)
                            : (isDark ? 0.24 : 0.08),
                      ),
                      blurRadius: filled ? 10 : 6,
                      offset: Offset(0, filled ? 3 : 2),
                    ),
                    if (filled)
                      BoxShadow(
                        color: shadowTint.withValues(alpha: isDark ? 0.16 : 0.14),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: (filled && NanoDevicePerformanceTier.instance.isHighRam)
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: buttonBody,
                  )
                : buttonBody,
          ),
        ),
      ),
    );
  }
}
