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
    this.radius = 999,
  });

  final Widget child;
  final Brightness? brightness;
  final bool isFocused,
      isListening,
      isProcessing,
      compact,
      transparent,
      showHandle;
  final double radius;

  /// Construye la cápsula flotante Liquid Glass con refracción óptica y sombra ambiente orgánica.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = NanoThemeExtension.maybeOf(context);
    final isDark = (brightness ?? theme.brightness) == Brightness.dark;
    final glassEnabled = ext?.glassEnabled ?? true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final neutral = isDark
        ? NanoDockPalette.darkSurface
        : NanoDockPalette.lightSurface;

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
    const Border? specularBorder = null;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: radius),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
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
                                const Color(0xFFFAF7FF).withValues(alpha: 0.34),
                                const Color(0xFFEDE8FA).withValues(alpha: 0.16),
                                const Color(0xFFFFFFFF).withValues(alpha: 0.05),
                                Colors.transparent,
                              ]
                            : [
                                const Color(0xFFFFFFFF).withValues(alpha: 0.68),
                                const Color(0xFFF3EEFA).withValues(alpha: 0.34),
                                const Color(0xFFFFFFFF).withValues(alpha: 0.10),
                                Colors.transparent,
                              ],
                        stops: const [0.0, 0.28, 0.58, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            // El shader líquido solo corre cuando hay actividad vocal o de inferencia;
            // en reposo evita repintar 60 FPS continuos sobre GPUs móviles.
            if (glassEnabled && (isListening || isProcessing))
              Positioned.fill(
                child: NanoNavBarLiquidSheen(
                  borderRadius: borderRadius,
                  isDark: isDark,
                  accent: Colors.white,
                  activeEnergy: true,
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

        // Evita BackdropFilter sigma=30 sobre WebViews/Android ≤ 8 GB: causaba
        // readback GPU completo por frame y caídas por debajo de 1 FPS en Mali.
        if (glassEnabled && NanoDevicePerformanceTier.instance.allowDockBackdropBlur) {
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
