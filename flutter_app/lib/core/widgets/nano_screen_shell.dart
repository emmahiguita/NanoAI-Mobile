import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import '../theme/nano_breakpoint.dart';
import 'nano_viewport_column.dart';
import 'navigation/nano_drawer_header.dart';

/// Shell compartido de las pantallas secundarias (Chat, Modelos, Settings, etc.).
///
/// Refleja la estética de alta gama sin redundancias: fondo ambiental cristalino,
/// tipografía nítida para el título de la sección y composición fluida.
class NanoScreenShell extends StatelessWidget {
  const NanoScreenShell({
    super.key,
    required this.title,
    required this.body,
    this.trailing,
    this.hideHeaderInPortrait = false,
    this.hideHeader = false,
    this.drawerInHeader = false,
    this.showBack,
    this.onBack,
    this.resizeToAvoidBottomInset = false,
    this.backgroundColor,
  });

  final String title;
  final Widget body;
  final Widget? trailing;
  final bool hideHeaderInPortrait;
  final bool hideHeader;
  final bool drawerInHeader;

  /// Color de fondo del Scaffold. Si es null, por defecto es transparente.
  final Color? backgroundColor;

  /// Muestra botón de retroceso. Por defecto (null): automático — visible
  /// solo si hay una ruta a la que volver (`Navigator.canPop` o `context.canPop`). Las rutas
  /// top-level empujadas (p.ej. /automation, /terminal/shell) lo muestran;
  /// las pestañas del shell no (el back del sistema cambia de pestaña).
  final bool? showBack;

  /// Callback opcional para manejar la navegación atrás de forma explícita.
  final VoidCallback? onBack;

  /// Si el body se encoge cuando el teclado abre (viewInsets). Chat pasa
  /// `false`: su Scaffold exterior (donde vive la barra universal) ya se
  /// encoge con el valor por defecto, y encoger también este shell interior
  /// sería un doble encogido. El resto de pantallas preservan el valor por
  /// defecto.
  final bool resizeToAvoidBottomInset;

  /// Mide el espacio que deja el Scaffold después de descontar los insets.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor ?? Colors.transparent,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final landscape =
                MediaQuery.orientationOf(context) == Orientation.landscape;
            final compact = NanoBreakpoints.isShort(constraints.maxHeight);
            final showHeader =
                !hideHeader && (landscape || !hideHeaderInPortrait);
            return NanoViewportColumn(
              header: showHeader ? _buildHeader(context, compact) : null,
              body: body,
            );
          },
        ),
      ),
    );
  }

  /// La fila conserva espacio para Atrás y el título en ventanas estrechas.
  Widget _buildHeader(BuildContext context, bool compact) {
    final colors = NanoThemeExtension.of(context).colors;
    final canGoBack = Navigator.of(context).canPop() || context.canPop();
    final back = showBack ?? canGoBack;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (back) ...[
          Semantics(
            label: 'Atrás',
            button: true,
            child: IconButton(
              onPressed: () {
                if (onBack != null) {
                  onBack!();
                } else if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/dashboard');
                }
              },
              icon: Icon(
                Icons.arrow_back_rounded,
                size: compact ? 18 : 20,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        // Título limpio de la pantalla sin redundancia de marca
        Expanded(
          child: Text(
            title,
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
          Flexible(
            flex: 3,
            child: SingleChildScrollView(
              primary: false,
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: actions,
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 2)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: drawerInHeader ? NanoDrawerHeader(child: header) : header,
    );
  }
}
