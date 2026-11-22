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
    this.actionLabel,
  });

  final NanoColors colors;
  final String targetRoute;
  final String? actionLabel;

  String get _resolvedLabel {
    if (actionLabel != null && actionLabel!.trim().isNotEmpty) {
      return actionLabel!;
    }
    if (targetRoute.startsWith('/models')) return 'Abrir Modelos';
    if (targetRoute.startsWith('/automation/messages')) {
      return 'Abrir Mensajes';
    }
    if (targetRoute.startsWith('/dashboard')) return 'Abrir Dashboard';
    if (targetRoute.startsWith('/business')) return 'Abrir Nano Negocio';
    return 'Abrir';
  }

  /// Determina si la ruta destino pertenece a una rama de `StatefulShellRoute`
  /// que requiere `context.go` en vez de `context.push` para evitar `GlobalKey` duplicada.
  bool get _isShellBranchRoute =>
      targetRoute.startsWith('/dashboard') ||
      targetRoute.startsWith('/automation') &&
          !targetRoute.startsWith('/automation/') ||
      targetRoute.startsWith('/store') ||
      targetRoute.startsWith('/models') ||
      targetRoute.startsWith('/terminal') ||
      targetRoute.startsWith('/database') ||
      targetRoute.startsWith('/settings') ||
      targetRoute.startsWith('/browser');

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _btn(
          bg: colors.primaryContainer,
          border: Border.all(
            color: colors.primary.withValues(alpha: 0.45),
            width: 0.9,
          ),
          onTap: () {
            Navigator.of(context).pop();
            if (_isShellBranchRoute) {
              context.go(targetRoute);
            } else {
              context.push(targetRoute);
            }
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.arrow_up_right_circle_fill,
                size: 16,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  _resolvedLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: colors.onPrimaryContainer,
                  ),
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
              color: colors.onSurface,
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
