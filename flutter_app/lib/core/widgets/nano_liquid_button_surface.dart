import 'dart:ui';
import 'package:flutter/material.dart';
import '../performance/nano_device_performance_tier.dart';
import '../theme/design_tokens.dart';
import '../theme/nano_motion.dart';

/// Superficie Liquid Glass profesional y reutilizable para botones principales.
///
/// Centraliza el acabado óptico (desenfoque sutil, gradiente calibrado desde
/// `colors.primary`, brillo especular fino y sombra limpia sin halo excesivo)
/// y se inyecta de forma universal en `AppTheme` (`FilledButton`, `ElevatedButton`)
/// y en `NanoGlassButton`.
class NanoLiquidButtonSurface extends StatelessWidget {
  const NanoLiquidButtonSurface({
    super.key,
    required this.colors,
    required this.isDark,
    required this.child,
    this.radius = 14,
    this.disabled = false,
    this.pressed = false,
    this.accentOverride,
  });

  final NanoColors colors;
  final bool isDark;
  final Widget child;
  final double radius;
  final bool disabled;
  final bool pressed;
  final Color? accentOverride;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final accent = NanoPaletteBrightness.buttonAccent(
      accentOverride ?? colors.primary,
      isDark,
    );
    final topColor = Color.lerp(accent, Colors.white, isDark ? 0.08 : 0.06)!
        .withValues(alpha: isDark ? 0.88 : 0.94);
    final bottomColor = Color.lerp(accent, Colors.black, isDark ? 0.16 : 0.08)!
        .withValues(alpha: isDark ? 0.94 : 0.98);
    final borderRadius = BorderRadius.circular(radius);

    final buttonBody = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, bottomColor],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.30),
          width: 0.65,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.24, 1.0],
            colors: [
              Colors.white.withValues(alpha: isDark ? 0.14 : 0.18),
              Colors.white.withValues(alpha: isDark ? 0.03 : 0.04),
              Colors.transparent,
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
                        alpha: isDark ? 0.28 : 0.10,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                    BoxShadow(
                      color: accent.withValues(alpha: isDark ? 0.14 : 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          // En gama baja y media omite BackdropFilter por botón (el gradiente ya tiene
          // opacidad 0.88–0.98), ahorrando múltiples pasadas de blur GPU por pantalla.
          child: ClipRRect(
            borderRadius: borderRadius,
            child: NanoDevicePerformanceTier.instance.isHighRam
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: buttonBody,
                  )
                : buttonBody,
          ),
        ),
      ),
    );
  }
}
