import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';

/// Átomos tipográficos limpios (sin tarjetas ni bordes) para la identidad del perfil.
///
/// - QUÉ HACE: Renderiza [NanoProfileBadgePill] (texto/punto limpio sin borde),
///   [NanoProfileSkillsWrap] (lista limpia separada por `·`) y [NanoProfileMetaItem].
/// - POR QUÉ: Elimina cajas y bordes repetitivos para lograr una lectura editorial
///   fluida y con contraste WCAG AA en modo claro y oscuro.
class NanoProfileBadgePill extends StatelessWidget {
  const NanoProfileBadgePill({
    super.key,
    required this.text,
    this.dotColor,
  });

  final String text;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dotColor != null) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          text,
          style: TextStyle(
            fontFamily: 'Inter',
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Presentación limpia de habilidades en línea sin cajitas ni bordes.
class NanoProfileSkillsWrap extends StatelessWidget {
  const NanoProfileSkillsWrap({super.key, required this.skills});
  final List<String> skills;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Text(
      skills.join('  ·  '),
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: colors.onSurfaceVariant,
      ),
    );
  }
}

/// Elemento compacto de metadato (ubicación, enlace web o correo de contacto).
class NanoProfileMetaItem extends StatelessWidget {
  const NanoProfileMetaItem({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: 'Inter', color: color, fontSize: 13),
        ),
      ),
    ],
  );
}
