// browser_window_top_bar_actions.part.dart — Acciones derechas de la barra superior del navegador.
// QUÉ HACE: Construye los controles contextuales derechos (Modo Música en YouTube, minimizar
//   reproductor, DevTools, vista dividida, selector de modo de ventana y menú de opciones).
// CÓMO FUNCIONA: Se integra como `part` de `browser_window_top_bar.dart` recibiendo el ancho
//   disponible (`isWide`) para ocultar controles de escritorio en teléfonos estrechos.
// POR QUÉ EXISTE: Separa los controles de acción de la barra URL cumpliendo SRP y < 199 líneas.

part of 'browser_window_top_bar.dart';

extension _BrowserWindowTopBarActions on _BrowserWindowTopBarState {
  /// Construye los botones de acción a la derecha del Omnibox cuando no está en edición.
  List<Widget> _buildTrailingActions({required bool isWide}) => [
    SizedBox(width: isWide ? 4 : 2),
    if (widget.showMinimizePlayer && widget.onMinimizePlayer != null)
      BrowserIconButton(
        icon: CupertinoIcons.chevron_down_circle,
        label: 'Minimizar reproductor y seguir buscando',
        onPressed: widget.onMinimizePlayer,
      ),
    if (isWide && widget.onToggleDevTools != null)
      BrowserIconButton(
        icon: Icons.developer_mode_rounded,
        label: widget.isDevToolsOpen ? 'Cerrar DevTools' : 'Abrir DevTools',
        onPressed: widget.onToggleDevTools,
      ),
    if (widget.onToggleDesktopMode != null)
      BrowserIconButton(
        icon: widget.isDesktopMode
            ? CupertinoIcons.desktopcomputer
            : CupertinoIcons.device_phone_portrait,
        label: widget.isDesktopMode
            ? 'Modo escritorio activo (toca para cambiar a móvil)'
            : 'Modo móvil activo (toca para cambiar a escritorio)',
        isActive: widget.isDesktopMode,
        onPressed: widget.onToggleDesktopMode,
      ),
    BrowserViewModeButton(
      mode: widget.displayMode,
      tabCount: widget.tabCount,
      onSelected: widget.onDisplayMode,
    ),
    BrowserOptionsButton(onOpen: widget.onOpenOptionsMenu),
  ];
}
