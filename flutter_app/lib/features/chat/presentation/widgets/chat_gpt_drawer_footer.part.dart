part of 'chat_gpt_drawer.dart';

/// QUÉ HACE: Renderiza la sección desplegable de conversaciones, buscador y barra rápida.
/// CÓMO FUNCIONA: Despliega búsqueda e historial al tocar y mantiene 4 accesos abajo.
/// POR QUÉ EXISTE: Mantiene la limpieza vertical del drawer sin cajas pesadas (< 140 lín.).
extension _ChatGptDrawerFooter on _ChatGptDrawerState {
  /// Bloque desplegable limpio de conversaciones (buscador, chat actual e historial).
  Widget _buildChatsSection(
    BuildContext context,
    ColorScheme scheme,
    List<ChatMessage> messages, {
    required bool canNewChat,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _accordionRow(
        icon: CupertinoIcons.chat_bubble_2,
        title: 'Conversaciones',
        subtitle: messages.isEmpty
            ? 'Buscar o abrir historial'
            : 'Chat activo (${messages.length} msg) e historial',
        expanded: _chatsExpanded,
        onTap: () => setState(() => _chatsExpanded = !_chatsExpanded),
        scheme: scheme,
        trailingExtra: canNewChat
            ? IconButton(
                tooltip: 'Nueva conversación',
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(30, 30),
                  fixedSize: const Size(30, 30),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  CupertinoIcons.square_pencil,
                  size: 16,
                  color: scheme.primary,
                ),
                onPressed: () {
                  widget.onCloseDrawer();
                  widget.onNewChat?.call();
                },
              )
            : null,
      ),
      if (_chatsExpanded)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSearchHeader(context, scheme, canNewChat: canNewChat),
              const SizedBox(height: 4),
              if (messages.isNotEmpty)
                _buildCurrentChatTile(context, messages, scheme),
              _buildSavedHistoryList(
                context,
                scheme,
                currentMessages: messages,
              ),
            ],
          ),
        ),
    ],
  );

  /// Campo de búsqueda compacto con acceso directo a nueva conversación.
  Widget _buildSearchHeader(
    BuildContext context,
    ColorScheme scheme, {
    required bool canNewChat,
  }) => Row(
    children: [
      Expanded(
        child: SizedBox(
          height: 36,
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Buscar en chats...',
              hintStyle: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.48),
              ),
              prefixIcon: Icon(
                CupertinoIcons.search,
                size: 15,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),
      if (canNewChat) ...[
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Nueva conversación',
          style: IconButton.styleFrom(
            minimumSize: const Size(36, 36),
            fixedSize: const Size(36, 36),
            padding: EdgeInsets.zero,
            backgroundColor: scheme.primary.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          icon: Icon(
            CupertinoIcons.square_pencil,
            size: 16.5,
            color: scheme.primary,
          ),
          onPressed: () {
            widget.onCloseDrawer();
            widget.onNewChat?.call();
          },
        ),
      ],
    ],
  );

  /// Barra inferior persistente para volver a Inicio u otras pestañas en 1 toque.
  Widget _buildFooter(BuildContext context, ColorScheme scheme) {
    final items = [
      (CupertinoIcons.house, 'Inicio', NanoDestination.automation),
      (CupertinoIcons.cube_box, 'Modelos', NanoDestination.models),
      (CupertinoIcons.chevron_left_slash_chevron_right, 'Terminal', NanoDestination.terminal),
      (CupertinoIcons.gear, 'Ajustes', NanoDestination.settings),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  widget.onCloseDrawer();
                  navigateFromNanoDrawer(item.$3);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.$1, size: 17, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 2),
                      Text(
                        item.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
