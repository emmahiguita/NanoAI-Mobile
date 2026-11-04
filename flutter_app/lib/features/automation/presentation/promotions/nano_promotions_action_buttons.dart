// nano_promotions_action_buttons.dart — Botones de acción limpios estilo Apple Glass.
//
// QUÉ HACE:
// Renderiza la botonera de acciones ('Ver oferta', 'Contactar', Guardar y Compartir)
// con estética profesional monocromática, sin colores neón ni tintes estridentes.
//
// CÓMO FUNCIONA:
// - Primario: Píldora de contraste neutral (negro en claro, blanco en oscuro).
// - Secundario e iconos: Cristal líquido translúcido con borde sutil de 0.8px y CupertinoIcons.
//
// POR QUÉ:
// Alinea la botonera con la estética de 'Herramientas' de iOS (< 140 líneas, SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class NanoPromotionsActionButtons extends StatelessWidget {
  const NanoPromotionsActionButtons({
    super.key,
    required this.isDark,
    required this.onVerMas,
    required this.onContactar,
    required this.onGuardar,
    required this.onCompartir,
  });

  final bool isDark;
  final VoidCallback onVerMas;
  final VoidCallback onContactar;
  final VoidCallback onGuardar;
  final VoidCallback onCompartir;

  @override
  Widget build(BuildContext context) {
    final primaryBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final primaryFg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final secondaryBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);
    final secondaryBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.07);
    final textCol = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);

    return Row(
      children: [
        Expanded(
          child: _pillBtn(
            label: 'Ver oferta',
            icon: CupertinoIcons.arrow_up_right,
            bgColor: primaryBg,
            fgColor: primaryFg,
            border: null,
            onTap: onVerMas,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _pillBtn(
            label: 'Contactar',
            icon: CupertinoIcons.chat_bubble,
            bgColor: secondaryBg,
            fgColor: textCol,
            border: Border.all(color: secondaryBorder, width: 0.8),
            onTap: onContactar,
          ),
        ),
        const SizedBox(width: 8),
        _iconBtn(
          icon: CupertinoIcons.bookmark,
          bgColor: secondaryBg,
          fgColor: textCol,
          border: secondaryBorder,
          onTap: onGuardar,
        ),
        const SizedBox(width: 6),
        _iconBtn(
          icon: CupertinoIcons.share,
          bgColor: secondaryBg,
          fgColor: textCol,
          border: secondaryBorder,
          onTap: onCompartir,
        ),
      ],
    );
  }

  Widget _pillBtn({
    required String label,
    required IconData icon,
    required Color bgColor,
    required Color fgColor,
    required BoxBorder? border,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: border,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: fgColor),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fgColor,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBtn({
    required IconData icon,
    required Color bgColor,
    required Color fgColor,
    required Color border,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: 0.8),
          ),
          child: Center(
            child: Icon(icon, size: 16, color: fgColor),
          ),
        ),
      ),
    );
  }
}
