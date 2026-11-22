part of 'chat_gpt_drawer.dart';

/// Cabecera y pie del drawer lateral de Chat (buscador, nuevo chat y Ajustes).
extension _ChatGptDrawerFooter on _ChatGptDrawerState {
  Widget _buildSearchHeader(
    BuildContext context,
    ColorScheme scheme,
    bool generating,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
    child: Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Buscar en chats...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurface.withValues(alpha: 0.48),
                ),
                prefixIcon: Icon(
                  CupertinoIcons.search,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.55,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Nuevo chat',
          onPressed: generating
              ? null
              : () {
                  Navigator.of(context).pop();
                  widget.onNewChat();
                },
          icon: const Icon(CupertinoIcons.square_pencil, size: 20),
        ),
      ],
    ),
  );

  List<Widget> _buildDrawerOptions(
    BuildContext context,
    ColorScheme scheme,
    ChatState state,
    ApiProviderKind? initialProvider,
    bool hasMessages,
  ) => [
    _drawerSectionLabel('OPCIONES DEL CHAT', scheme),
    if (hasMessages) ...[
      _drawerActionTile(
        icon: CupertinoIcons.book,
        label: 'Modo lectura',
        onTap: () {
          Navigator.of(context).pop();
          widget.onOpenReadingMode();
        },
      ),
      _drawerActionTile(
        icon: CupertinoIcons.doc_text,
        label: 'Exportar a PDF',
        onTap: () {
          Navigator.of(context).pop();
          widget.onExportPdf();
        },
      ),
      _drawerActionTile(
        icon: CupertinoIcons.doc_plaintext,
        label: 'Exportar a Markdown',
        onTap: () {
          Navigator.of(context).pop();
          widget.onExportMarkdown();
        },
      ),
    ],
    _drawerActionTile(
      icon: CupertinoIcons.waveform_path,
      label: 'Trazas de ejecución (DAG)',
      onTap: () {
        final rootCtx = Navigator.of(context, rootNavigator: true).context;
        Navigator.of(context).pop();
        ChatExecutionTraceSheet.show(rootCtx);
      },
    ),
    if (hasMessages && !state.generating)
      _drawerActionTile(
        icon: CupertinoIcons.trash,
        label: 'Limpiar chat actual',
        onTap: () {
          Navigator.of(context).pop();
          widget.onClearChat();
        },
      ),
    Divider(
      height: 16,
      indent: 14,
      endIndent: 14,
      color: scheme.onSurface.withValues(alpha: 0.08),
    ),
    _drawerSectionLabel('MODELOS Y APIS', scheme),
    _drawerActionTile(
      icon: CupertinoIcons.cube_box,
      label: 'Modelos locales',
      onTap: () {
        Navigator.of(context).pop();
        context.go('/models');
      },
    ),
    _drawerActionTile(
      icon: CupertinoIcons.slider_horizontal_3,
      label: 'Proveedores API y claves',
      onTap: () {
        Navigator.of(context).pop();
        Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => McpApiProviderSettingsCard(
              initialProvider: initialProvider,
            ),
          ),
        );
      },
    ),
  ];

  Widget _buildFooter(
    BuildContext context,
    ColorScheme scheme,
    String engineLabel,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    child: Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: scheme.primary.withValues(alpha: 0.14),
          child: Icon(
            CupertinoIcons.sparkles,
            size: 15,
            color: scheme.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Nano Chat',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              Text(
                engineLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: scheme.onSurface.withValues(alpha: 0.60),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Ajustes',
          onPressed: () {
            Navigator.of(context).pop();
            context.go('/settings');
          },
          icon: const Icon(CupertinoIcons.gear, size: 18),
        ),
      ],
    ),
  );
}
