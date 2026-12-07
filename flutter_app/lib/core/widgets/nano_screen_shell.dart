import 'package:flutter/material.dart';

import '../theme/nano_breakpoint.dart';
import 'nano_top_bar.dart';
import 'nano_viewport_column.dart';

/// Shell compartido de las pantallas secundarias (Chat, Modelos, Settings, etc.).
///
/// Refleja la estética de alta gama sin redundancias: fondo ambiental cristalino,
/// tipografía nítida para el título de la sección y composición fluida.
class NanoScreenShell extends StatelessWidget {
  const NanoScreenShell({
    super.key,
    required this.title,
    required this.body,
    this.scaffoldKey,
    this.drawer,
    this.onDrawerChanged,
    this.headerCenter,
    this.trailing,
    this.hideHeaderInPortrait = false,
    this.hideHeader = false,
    this.drawerInHeader = false,
    this.alwaysShowDrawer = false,
    this.showBack,
    this.onBack,
    this.headerPadding,
    this.resizeToAvoidBottomInset = false,
    this.backgroundColor,
  });

  final Key? scaffoldKey;
  final Widget? drawer;
  final DrawerCallback? onDrawerChanged;
  final Widget? headerCenter;
  final String title;
  final Widget body;
  final Widget? trailing;
  final bool hideHeaderInPortrait;
  final bool hideHeader;
  final bool drawerInHeader;
  final bool alwaysShowDrawer;

  /// Color de fondo del Scaffold. Si es null, por defecto es transparente.
  final Color? backgroundColor;

  /// Muestra botón de retroceso. Por defecto (null): automático — visible
  /// solo si hay una ruta a la que volver (`Navigator.canPop` o `context.canPop`). Las rutas
  /// top-level empujadas (p.ej. /automation, /terminal/shell) lo muestran;
  /// las pestañas del shell no (el back del sistema cambia de pestaña).
  final bool? showBack;

  /// Callback opcional para manejar la navegación atrás de forma explícita.
  final VoidCallback? onBack;

  /// Padding opcional de la cabecera superior [NanoTopBar].
  final EdgeInsetsGeometry? headerPadding;

  /// Ajusta este cuerpo al teclado cuando la pantalla gestiona su propio editor.
  final bool resizeToAvoidBottomInset;

  /// Mide el espacio que deja el Scaffold después de descontar los insets.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      drawer: drawer,
      onDrawerChanged: onDrawerChanged,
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

  /// Delega la cabecera al componente universal NanoTopBar.
  Widget _buildHeader(BuildContext context, bool compact) {
    final resolvedTrailing = trailing == null
        ? null
        : headerCenter != null
        ? trailing!
        : Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                primary: false,
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: trailing!,
              ),
            ),
          );
    return NanoTopBar(
      title: title,
      center: headerCenter,
      drawerInHeader: drawerInHeader,
      alwaysShowDrawer: alwaysShowDrawer,
      showBack: showBack,
      onBack: onBack,
      compact: compact,
      padding: headerPadding,
      trailing: resolvedTrailing,
    );
  }
}
