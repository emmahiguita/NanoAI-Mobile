// nano_personal_glass_tabs.dart — Pestañas Liquid Glass para Nano Personal.
// QUÉ HACE: Renderiza la barra de pestañas con cápsula violeta translúcida y scroll fluido.
// POR QUÉ: Resuelve recortes horizontales y mantiene DefaultTabController sin duplicar estado.
library;

import 'package:flutter/material.dart';
import 'nano_personal_liquid_theme.dart';

class NanoPersonalGlassTabs extends StatelessWidget {
  const NanoPersonalGlassTabs({super.key, required this.labels});
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final p = NanoPersonalLiquidPalette.of(context);
    final baseStyle = Theme.of(context).textTheme.titleSmall;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: EdgeInsets.zero,
        dividerColor: p.crystalBorder,
        dividerHeight: 0.6,
        splashBorderRadius: BorderRadius.circular(12),
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: p.translucentLavender,
        ),
        labelColor: p.primaryText,
        unselectedLabelColor: p.secondaryText,
        labelStyle: baseStyle?.copyWith(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        unselectedLabelStyle: baseStyle?.copyWith(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w500,
          fontSize: 13.5,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 14),
        tabs: [for (final label in labels) Tab(height: 36, text: label)],
      ),
    );
  }
}
