part of 'nano_drawer_content_inset.dart';

/// Mantiene el mismo tamaño de página mientras la superficie lateral se superpone.
extension _NanoDrawerViewport on _NanoDrawerContentInsetState {
  /// Reserva solo el espacio inferior que necesita el acceso flotante al menú.
  Widget _buildDrawerViewport({
    required NanoDrawerLayout layout,
    required double viewInsetsBottom,
    required Animation<double> progress,
    required Animation<double> side,
    required bool isDrawerOpen,
    required bool showMenu,
    required bool hasRail,
    required bool hasInlineHeader,
    required Widget content,
  }) {
    final floatingAccess =
        hasRail && !hasInlineHeader && viewInsetsBottom == 0;
    final reserve = floatingAccess
        ? NanoDrawerLayout.floatingAccessReserve
        : 0.0;
    final page = _DrawerReserveMediaQuery(
      reserve: reserve,
      child: IgnorePointer(
        ignoring: isDrawerOpen,
        child: ExcludeFocus(
          excluding: isDrawerOpen,
          child: ExcludeSemantics(
            excluding: isDrawerOpen,
            child: NanoDrawerHeaderScope(
              registry: _headers,
              inlineEnabled: hasInlineHeader,
              drawerVisible: showMenu,
              child: content,
            ),
          ),
        ),
      ),
    );

    // Mantiene la página fija en Offset.zero con RepaintBoundary: trasladar un
    // PlatformView (InAppWebView Hybrid Composition con video activo) en cada
    // cuadro bloqueaba SurfaceFlinger/UI Thread a ~16.5 FPS en logcat.
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: ClipRect(child: page)),
        Offstage(
          offstage: showMenu,
          child: ExcludeFocus(excluding: showMenu, child: widget.floatingLayer),
        ),
        NanoDrawerMotionScope(
          progress: progress,
          side: side,
          child: widget.navigationLayer(layout, showMenu, hasInlineHeader),
        ),
      ],
    );
  }
}

/// Conserva el nodo [MediaQuery] en la misma profundidad del árbol para no remontar
/// rutas hijas mientras aísla la lectura de métricas respecto a [NanoDrawerContentInset].
class _DrawerReserveMediaQuery extends StatelessWidget {
  const _DrawerReserveMediaQuery({required this.reserve, required this.child});

  final double reserve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final data = reserve == 0
        ? media
        : media.copyWith(
            padding: media.padding.copyWith(bottom: media.padding.bottom + reserve),
            viewPadding: media.viewPadding.copyWith(
              bottom: media.viewPadding.bottom + reserve,
            ),
          );
    return MediaQuery(data: data, child: child);
  }
}
