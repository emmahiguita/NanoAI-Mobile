// nano_metallic_badge.dart — Insignia metálica líquida reutilizable en squircle iOS.
// QUÉ HACE: Renderiza un contenedor squircle con borde especular y gradiente metálico.
// CÓMO FUNCIONA: Acepta un gradiente explícito o genera uno metálico desde un color semántico.
// POR QUÉ: Unifica el material profesional de iconos entre Inicio, Modelos y Tienda sin duplicar código.
library;

import 'package:flutter/material.dart';

/// Insignia squircle con acabado metálico líquido estilo iOS.
class NanoMetallicBadge extends StatelessWidget {
  const NanoMetallicBadge({
    super.key,
    required this.icon,
    required this.badgeGradient,
    required this.specularColor,
    this.size = 42,
    this.neutral = false,
  });

  /// Construye un gradiente metálico equilibrado a partir de un color semántico.
  factory NanoMetallicBadge.fromColor({
    Key? key,
    required Widget icon,
    required Color accentColor,
    double size = 42,
    bool neutral = false,
  }) {
    final top = Color.lerp(accentColor, Colors.white, 0.16) ?? accentColor;
    final bottom = Color.lerp(accentColor, Colors.black, 0.24) ?? accentColor;
    return NanoMetallicBadge(
      key: key,
      icon: icon,
      size: size,
      neutral: neutral,
      specularColor: accentColor,
      badgeGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [top, bottom],
      ),
    );
  }

  final Widget icon;
  final Gradient badgeGradient;
  final Color specularColor;
  final double size;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final reflection = neutral ? const Color(0xFFB9B9BF) : specularColor;
    final outerRadius = size * 13 / 42;
    final innerRadius = size * 12 / 42;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(outerRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.90),
            reflection.withValues(alpha: 0.60),
            Colors.white.withValues(alpha: 0.20),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: reflection.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.2),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(innerRadius),
          gradient: neutral
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF38383C), Color(0xFF161618)],
                )
              : badgeGradient,
        ),
        child: Center(child: icon),
      ),
    );
  }
}
