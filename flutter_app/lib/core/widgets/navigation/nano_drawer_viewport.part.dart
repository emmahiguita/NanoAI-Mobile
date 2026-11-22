part of 'nano_drawer_content_inset.dart';

/// Mantiene el mismo tamaño de página mientras la superficie lateral se superpone.
extension _NanoDrawerViewport on _NanoDrawerContentInsetState {
  /// Reserva solo el espacio inferior que necesita el acceso flotante al menú.
  Widget _buildDrawerViewport({
    required NanoDrawerLayout layout,
    required MediaQueryData media,
    required Animation<double> progress,
    required Animation<double> side,
    required bool isDrawerOpen,
    required bool showMenu,
    required bool hasRail,
    required bool hasInlineHeader,
    required Widget content,
  }) {
    final floatingAccess =
        hasRail && !hasInlineHeader && media.viewInsets.bottom == 0;
    final reserve = floatingAccess
        ? NanoDrawerLayout.floatingAccessReserve
        : 0.0;
    final page = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: media.padding.bottom + reserve),
        viewPadding: media.viewPadding.copyWith(
          bottom: media.viewPadding.bottom + reserve,
        ),
      ),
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
