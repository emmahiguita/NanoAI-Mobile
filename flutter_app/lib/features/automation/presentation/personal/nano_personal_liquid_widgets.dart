// nano_personal_liquid_widgets.dart — Fondo y superficies Liquid Glass para Nano Personal.
// QUÉ HACE: Provee NanoLiquidBackground y NanoGlassSurface con blur opcional acotado.
// POR QUÉ: Reproduce profundidad óptica y reflejos iOS sin saturar GPU ni reconstruir lógica.
library;

import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import 'nano_personal_liquid_theme.dart';

/// Fondo limpio alineado al color base del tema activo.
class NanoLiquidBackground extends StatelessWidget {
  const NanoLiquidBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = NanoPersonalLiquidPalette.of(context);
    return ColoredBox(color: p.baseBackground, child: child);
  }
}

/// Superficie cristalina con borde luminoso y blur opcional acotado a cabeceras.
class NanoGlassSurface extends StatelessWidget {
  const NanoGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.useBlur = false,
    this.blurSigma = 14,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool useBlur;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final p = NanoPersonalLiquidPalette.of(context);
    final radius = BorderRadius.circular(borderRadius);
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.glassFillStart, p.glassFillEnd],
        ),
        border: Border.all(color: p.crystalBorder, width: 1.1),
        boxShadow: [
          BoxShadow(color: p.softShadow, blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: child,
    );
    final tier = NanoDevicePerformanceTier.instance;
    if (!useBlur || !tier.allowGlassBackdropBlur) {
      return Padding(padding: margin, child: body);
    }
    final sigma = blurSigma.clamp(0.0, tier.maxGlassBlurSigma);
    return Padding(
      padding: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: body,
        ),
      ),
    );
  }
}
