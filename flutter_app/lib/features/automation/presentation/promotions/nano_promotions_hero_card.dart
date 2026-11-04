// nano_promotions_hero_card.dart — Card destacada limpia estilo iOS Liquid Glass.
//
// QUÉ HACE:
// Presenta la oferta o aviso principal con diseño Apple sobrio:
// píldora sutil neutral, tipografía limpia, sin colores estridentes y acciones ergonómicas.
//
// CÓMO FUNCIONA:
// - Integra NanoPromotionsActionButtons en modo monocromático neutral.
// - Conecta con SharePlus y HapticFeedback para compartir y guardar.
//
// POR QUÉ:
// Mantiene el diseño fiel al estándar visual de 'Herramientas' (< 130 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/design_tokens.dart';
import 'nano_promotions_action_buttons.dart';

class NanoPromotionsHeroCard extends StatelessWidget {
  const NanoPromotionsHeroCard({
    super.key,
    required this.onVerMas,
    required this.onContactar,
  });

  final VoidCallback onVerMas;
  final VoidCallback onContactar;

  void _sharePromo() {
    HapticFeedback.lightImpact();
    SharePlus.instance.share(
      ShareParams(
        text:
            'Descubre la nueva Automatización con IA y WhatsApp en Nano AI: respuestas inteligentes y catálogo.',
        subject: 'Nano Promociones — Automatización con IA',
      ),
    );
  }

  void _savePromo(BuildContext context) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Aviso guardado en favoritos'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;

    final bgColors = dark
        ? [const Color(0xFF141824), const Color(0xFF0F121C)]
        : [const Color(0xFFFFFFFF), const Color(0xFFF8FAFC)];
    final borderCol = dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.07);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bgColors,
        ),
        border: Border.all(color: borderCol, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: dark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.06),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  'AVISO DESTACADO',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Icon(
                CupertinoIcons.bell,
                color: colors.textSecondary,
                size: 15,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Automatización WhatsApp + IA',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              letterSpacing: -0.2,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            'Respuestas inteligentes locales, catálogo y captación sin salir de tu móvil.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: colors.textSecondary,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          NanoPromotionsActionButtons(
            isDark: dark,
            onVerMas: onVerMas,
            onContactar: onContactar,
            onGuardar: () => _savePromo(context),
            onCompartir: _sharePromo,
          ),
        ],
      ),
    );
  }
}
