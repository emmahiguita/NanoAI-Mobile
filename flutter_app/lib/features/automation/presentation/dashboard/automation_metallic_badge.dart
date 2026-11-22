import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_metallic_badge.dart';

/// Reutiliza simbolos Nano en una superficie compacta y adaptable al tema.
class AutomationMetallicBadge extends StatelessWidget {
  const AutomationMetallicBadge({
    super.key,
    required this.icon,
    required this.badgeGradient,
    required this.specularColor,
    required this.isDark,
    required this.neutral,
  });
  final Widget icon;
  final Gradient badgeGradient;
  final Color specularColor;
  final bool isDark, neutral;

  @override
  Widget build(BuildContext context) {
    return NanoMetallicBadge(
      icon: icon,
      badgeGradient: badgeGradient,
      specularColor: specularColor,
      neutral: neutral,
    );
  }
}
