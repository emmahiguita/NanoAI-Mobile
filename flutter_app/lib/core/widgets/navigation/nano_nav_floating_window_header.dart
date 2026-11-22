import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/design_tokens.dart';
import 'nano_drawer_drop_button.dart';
import 'nano_drawer_layout.dart';
import 'nano_owl_flight.dart';

/// Cabecera ejecutiva del panel lateral con marca Nano AI ('AI' en azul),
/// cara del búho arrastrable hacia la barra inferior o al lado opuesto y botón de cierre.
class NanoNavFloatingWindowHeader extends StatelessWidget {
  const NanoNavFloatingWindowHeader({
    super.key,
    required this.onClose,
    required this.onRestoreBar,
    this.onSideChange,
  });

  final VoidCallback onClose, onRestoreBar;
  final ValueChanged<bool>? onSideChange;

  /// Alinea la marca con los iconos del menú, sitúa el búho interactivo al lado
  /// y presenta un cierre circular refinado.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final nanoColors = NanoThemeExtension.of(context).colors;
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
        2,
        NanoDrawerLayout.indicatorInset,
        6,
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(
                TextSpan(
                  style: (theme.textTheme.titleLarge ?? const TextStyle())
                      .copyWith(
                        fontFamily: 'Inter',
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.45,
                        color: colors.onSurface,
                      ),
                  children: [
                    const TextSpan(text: 'Nano '),
                    TextSpan(
                      text: 'AI',
                      style: TextStyle(color: nanoColors.accent),
                    ),
                  ],
                ),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
          const SizedBox(width: 8),
          NanoDrawerDropButton(
            size: 44,
            role: NanoOwlAnchorRole.drawerPanel,
            tooltip:
                'Arrastra hacia abajo para barra inferior o a los lados para cambiar de borde',
            onOpen: onClose,
            onRestoreBar: onRestoreBar,
            onSideChange: onSideChange,
          ),
          const SizedBox(width: 8),
          _NanoDrawerClosePill(
            isDark: isDark,
            colors: colors,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// Botón de cierre circular de estética ejecutiva con superficie traslúcida sutil.
class _NanoDrawerClosePill extends StatelessWidget {
  const _NanoDrawerClosePill({
    required this.isDark,
    required this.colors,
    required this.onPressed,
  });

  final bool isDark;
  final ColorScheme colors;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Cerrar menú de navegación',
      child: Tooltip(
        message: 'Cerrar menú de navegación',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onPressed();
            },
            customBorder: const CircleBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                child: Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.onSurface.withValues(
                      alpha: isDark ? 0.08 : 0.06,
                    ),
                    border: Border.all(
                      color: colors.onSurface.withValues(
                        alpha: isDark ? 0.13 : 0.09,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 13.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
