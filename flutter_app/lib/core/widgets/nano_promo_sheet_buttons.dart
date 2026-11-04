// nano_promo_sheet_buttons.dart — Botones de acción estilo iOS Liquid Glass para el modal.
//
// QUÉ HACE:
// Presenta los botones de confirmación ('Abrir en Nano Negocio') y descarte ('Más tarde').
//
// CÓMO FUNCIONA:
// - Material con Container squircle, bordes y tipografía Inter.
//
// POR QUÉ:
// Mantiene 'nano_promo_sheet.dart' bajo 170 líneas (SOLID).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../theme/design_tokens.dart';

class NanoPromoSheetButtons extends StatelessWidget {
  const NanoPromoSheetButtons({
    super.key,
    required this.colors,
    required this.targetRoute,
  });

  final NanoColors colors;
  final String targetRoute;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _btn(
          bg: colors.primary,
          border: null,
          onTap: () {
            Navigator.of(context).pop();
            context.push(targetRoute);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.arrow_up_right_circle_fill,
                size: 16,
                color: colors.onAccent,
              ),
              const SizedBox(width: 8),
              Text(
                'Abrir en Nano Negocio',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: colors.onAccent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _btn(
          bg: Colors.transparent,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.50),
            width: 0.8,
          ),
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Más tarde',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _btn({
    required Color bg,
    required BoxBorder? border,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: border,
          ),
          child: child,
        ),
      ),
    );
  }
}
