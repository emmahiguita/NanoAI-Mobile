// Cápsula del dock con desenfoque del fondo, tinte neutro y reflejo táctil.
library;

import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../performance/nano_device_performance_tier.dart';
import '../../theme/design_tokens.dart';
import 'nano_dock_palette.dart';
import 'nano_nav_bar_elastic_shell.dart';
import 'nano_nav_bar_liquid_sheen.dart';

class NanoNavBarContainer extends StatelessWidget {
  /// Espaciado vertical interno compacto de la cápsula Liquid Glass.
  static const double verticalPadding = 2;

  const NanoNavBarContainer({
    super.key,
    required this.child,
    this.brightness,
    this.isFocused = false,
    this.isListening = false,
    this.isProcessing = false,
    this.compact = false,
    this.transparent = false,
    this.showHandle = false,
    this.allowBackdropBlur = true,
    this.radius = 999,
  });

  final Widget child;
  final Brightness? brightness;
  final bool isFocused,
      isListening,
      isProcessing,
      compact,
      transparent,
      showHandle,
      allowBackdropBlur;
  final double radius;

  /// Construye la cápsula flotante Liquid Glass con refracción óptica y sombra ambiente orgánica.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ext = NanoThemeExtension.maybeOf(context);
    final effectiveBrightness = brightness ?? theme.brightness;
    final isDark = effectiveBrightness == Brightness.dark;
    final glassEnabled = ext?.glassEnabled ?? true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final neutral = NanoDockPalette.surface(context, effectiveBrightness);
    final rimPeak = Color.lerp(Colors.white, scheme.primary, isDark ? 0.18 : 0.12)!;
    final rimMid = Color.lerp(scheme.surface, scheme.primaryContainer, isDark ? 0.36 : 0.42)!;

    // Gradiente especular Liquid Glass estilo iOS 2026 (incidencia de luz superior)
    final glassGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? [
              neutral.withValues(alpha: transparent ? 0.80 : 0.90),
              neutral.withValues(alpha: transparent ? 0.72 : 0.84),
            ]
          : [
              neutral.withValues(alpha: transparent ? 0.84 : 0.94),
              neutral.withValues(alpha: transparent ? 0.76 : 0.88),
            ],
    );

    // Cápsula flotante limpia sin borde perimetral visible.
    // Limita el radio animado a 32 dp (estadio completo en barras de 56 dp) para
    // evitar un salto de 22 -> 999 que hacía el morph instantáneo en 1.5 ms.
    const Border? specularBorder = null;
    final effectiveRadius = radius > 32.0 ? 32.0 : radius;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: effectiveRadius),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, animRadius, _) {
        final borderRadius = BorderRadius.circular(animRadius);

        // Superficie interna con tinte gradiente, brillo líquido reactivo al giroscopio y padding.
        Widget surface = Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: glassEnabled ? glassGradient : null,
                  color: glassEnabled ? null : neutral,
                  border: specularBorder,
                ),
              ),
            ),
            // Degradado blanco perlado tipo sustancia viscosa viva emanando desde la
            // membrana del búho hacia la cápsula de la barra (cero costo CPU en reposo).
            if (glassEnabled)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      gradient: RadialGradient(
                        center: const Alignment(0.92, 0.0),
                        radius: 1.55,
                        colors: isDark
                            ? [
                                rimPeak.withValues(alpha: 0.30),
                                rimMid.withValues(alpha: 0.18),
                                Colors.white.withValues(alpha: 0.05),
                                Colors.transparent,
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.68),
                                rimMid.withValues(alpha: 0.36),
                                Colors.white.withValues(alpha: 0.10),
                                Colors.transparent,
                              ],
                        stops: const [0.0, 0.28, 0.58, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            // El shader SDF Smooth Union se despierta bajo demanda al tocar/arrastrar
            // o durante actividad vocal/IA; en reposo duerme su ticker (0 % GPU).
            if (glassEnabled && !NanoDevicePerformanceTier.instance.isLowRam)
              Positioned.fill(
                child: NanoNavBarLiquidSheen(
                  borderRadius: borderRadius,
                  isDark: isDark,
                  accent: scheme.primary,
                  activeEnergy: isListening || isProcessing,
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 6 : 8,
                vertical: verticalPadding,
              ),
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ],
        );

        // Evita BackdropFilter sobre WebViews vivos (evita readback GPU Mali por frame).
        if (glassEnabled &&
            allowBackdropBlur &&
            NanoDevicePerformanceTier.instance.allowDockBackdropBlur) {
          surface = BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: surface,
          );
        }

        // Contenedor flotante elástico: expansión/estiramiento líquido + doble sombra + clip
        return NanoNavBarElasticShell(
          activeEnergy: isListening || isProcessing,
          child: Semantics(
            container: true,
            label: 'Barra de navegación flotante Nano',
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.08),
                    blurRadius: 24,
                    spreadRadius: -2,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
                    blurRadius: 8,
                    spreadRadius: 0,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(borderRadius: borderRadius, child: surface),
            ),
          ),
        );
      },
    );
  }
}
