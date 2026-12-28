// chat_gpt_drawer_tools.part.dart — Tarjeta vertical de acciones, modelos y APIs del Chat.
// QUÉ HACE: Agrupa herramientas del chat actual, conexiones locales/API y utilidades de tarjeta.
// CÓMO FUNCIONA: Usa tarjetas opaco-satinadas con borde hairline y delega acciones a ChatScreen.
// POR QUÉ EXISTE: Separa acciones/conexiones de la tarjeta de estado y conversaciones (< 160 lín.).
part of 'chat_gpt_drawer.dart';

extension _ChatGptDrawerTools on _ChatGptDrawerState {
  Widget _drawerActionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? tint,
  }) => ListTile(
    dense: true,
    visualDensity: const VisualDensity(vertical: -2),
    contentPadding: const EdgeInsets.fromLTRB(44, 0, 16, 0),
    leading: Icon(icon, size: 17.5, color: tint),
    title: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: tint,
      ),
    ),
    onTap: onTap,
  );

  /// Sección desplegable con acciones del chat actual, modelos locales y claves API.
  Widget _buildChatToolsSection(
    BuildContext context,
    ColorScheme scheme,
    ChatState state,
    ApiProviderKind? initialProvider,
    bool hasMessages,
    bool isDesktopViewport,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _accordionRow(
        icon: CupertinoIcons.slider_horizontal_3,
        title: 'Opciones del Chat',
        subtitle: 'Lectura, PDF/MD, DAG, modelos y APIs',
        expanded: _toolsExpanded,
        onTap: () => setState(() => _toolsExpanded = !_toolsExpanded),
        scheme: scheme,
      ),
      if (_toolsExpanded) ...[
        if (hasMessages) ...[
          if (!isDesktopViewport)
            _drawerActionTile(
              icon: CupertinoIcons.book,
              label: 'Modo lectura',
              onTap: () {
                widget.onCloseDrawer();
                widget.onOpenReadingMode();
              },
            ),
          _drawerActionTile(
            icon: CupertinoIcons.doc_text,
            label: 'Exportar a PDF',
            onTap: () {
              widget.onCloseDrawer();
              widget.onExportPdf();
            },
          ),
          _drawerActionTile(
            icon: CupertinoIcons.doc_plaintext,
            label: 'Exportar a Markdown',
            onTap: () {
              widget.onCloseDrawer();
              widget.onExportMarkdown();
            },
          ),
        ],
        _drawerActionTile(
          icon: CupertinoIcons.waveform_path,
          label: 'Trazas de ejecución (DAG)',
          onTap: () {
            widget.onCloseDrawer();
            final rootCtx = AppRouter.rootNavigatorKey.currentContext;
            if (rootCtx != null) ChatExecutionTraceSheet.show(rootCtx);
          },
        ),
        if (widget.showModelOptions) ...[
          _drawerActionTile(
            icon: CupertinoIcons.cube_box,
            label: 'Modelos locales',
            onTap: () {
              widget.onCloseDrawer();
              AppRouter.router.go('/models');
            },
          ),
          _drawerActionTile(
            icon: CupertinoIcons.slider_horizontal_3,
            label: 'Proveedores API y claves',
            onTap: () {
              widget.onCloseDrawer();
              AppRouter.rootNavigatorKey.currentState?.push<void>(
                MaterialPageRoute(
                  builder: (_) => McpApiProviderSettingsCard(
                    initialProvider: initialProvider,
                  ),
                ),
              );
            },
          ),
        ],
        if (hasMessages && !state.generating)
          _drawerActionTile(
            icon: CupertinoIcons.trash,
            label: 'Limpiar chat actual',
            tint: scheme.error,
            onTap: () {
              widget.onCloseDrawer();
              widget.onClearChat();
            },
          ),
      ],
    ],
  );

  /// Renderiza la sección del menú global permitiendo alternar Terminal sin salir del Chat.
  Widget _buildNanoNavSection(ColorScheme scheme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
          8,
          NanoDrawerLayout.indicatorInset,
          4,
        ),
        child: Text(
          'MENÚ NANO',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: scheme.onSurface.withValues(alpha: 0.48),
          ),
        ),
      ),
      NanoNavDrawerContent(
        selected: widget.terminalOpen ? NanoDestination.terminal : null,
        location: '/chat',
        onDestinationSelected: (dest) {
          widget.onCloseDrawer();
          if (dest == NanoDestination.terminal && widget.onToggleTerminal != null) {
            widget.onToggleTerminal!();
            return;
          }
          navigateFromNanoDrawer(dest);
        },
        onCloseMenu: widget.onCloseDrawer,
      ),
    ],
  );
}
