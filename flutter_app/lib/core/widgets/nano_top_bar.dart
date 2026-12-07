import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import 'navigation/nano_drawer_header.dart';

/// Barra de navegación superior universal y reutilizable de Nano.
///
/// Unifica botón de retroceso, título o contenido central (como pestañas de consola),
/// acciones a la derecha y el control del drawer sin repetir cabeceras artesanales.
class NanoTopBar extends StatelessWidget {
  const NanoTopBar({
    super.key,
    this.title,
    this.center,
    this.trailing,
    this.drawerInHeader = true,
    this.alwaysShowDrawer = false,
    this.showBack,
    this.onBack,
    this.fallbackRoute = '/dashboard',
    this.compact = false,
    this.padding,
  });

  final String? title;
  final Widget? center;
  final Widget? trailing;
  final bool drawerInHeader;
  final bool alwaysShowDrawer;
  final bool? showBack;
  final VoidCallback? onBack;
  final String fallbackRoute;
  final bool compact;
  final EdgeInsetsGeometry? padding;

  /// Compone la fila superior respetando retroceso automático y drawer en cabecera.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final canGoBack = Navigator.of(context).canPop() || context.canPop();
    final back = showBack ?? canGoBack;

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (back) ...[
          Semantics(
            label: 'Atrás',
            button: true,
            child: IconButton(
              tooltip: 'Atrás',
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(38, 38),
                fixedSize: const Size(38, 38),
                padding: EdgeInsets.zero,
              ),
              onPressed: () {
                if (onBack != null) {
                  onBack!();
                } else if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(fallbackRoute);
                }
              },
              icon: Icon(
                Icons.arrow_back_rounded,
                size: compact ? 18 : 20,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 2),
        ],
        if (center != null || trailing == null)
          Expanded(
            child:
                center ??
                Text(
                  title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: colors.textPrimary,
                    fontSize: compact ? 15 : 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
          )
        else
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: colors.textPrimary,
                fontSize: compact ? 15 : 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ),
        if (trailing case final actions?) ...[
          const SizedBox(width: 8),
          actions,
        ],
      ],
    );

    final resolvedPadding =
        padding ??
        (compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 2)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 6));

    return Padding(
      padding: resolvedPadding,
      child: drawerInHeader
          ? NanoDrawerHeader(alwaysShow: alwaysShowDrawer, child: row)
          : row,
    );
  }
}
