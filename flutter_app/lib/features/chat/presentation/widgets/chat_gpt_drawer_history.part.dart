part of 'chat_gpt_drawer.dart';

extension _ChatGptDrawerParts on _ChatGptDrawerState {
  TextStyle _sectionLabelStyle(ColorScheme scheme) => TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    color: scheme.onSurface.withValues(alpha: 0.48),
  );

  Widget _buildHistorySectionHeader(
    ColorScheme scheme, {
    required bool canClear,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 8, 2),
    child: Row(
      children: [
        Expanded(
          child: Text('CHATS RECIENTES', style: _sectionLabelStyle(scheme)),
        ),
        if (canClear)
          IconButton(
            tooltip: 'Borrar historial guardado',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            padding: EdgeInsets.zero,
            icon: Icon(
              CupertinoIcons.trash,
              size: 14,
              color: scheme.onSurface.withValues(alpha: 0.48),
            ),
            onPressed: () async {
              await ChatHistoryStore().clearArchive();
              if (!mounted) return;
              setState(
                () => _historyFuture = ChatHistoryStore().restoreArchive(),
              );
            },
          ),
      ],
    ),
  );

  Widget _buildCurrentChatTile(
    BuildContext context,
    List<ChatMessage> messages,
    ColorScheme scheme,
  ) {
    final firstUser = messages.firstWhere(
      (m) => m.sender == MessageSender.user,
      orElse: () => messages.first,
    );
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(
        CupertinoIcons.chat_bubble_fill,
        size: 16,
        color: scheme.primary,
      ),
      title: Text(
        firstUser.text.trim(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.primary,
        ),
      ),
      trailing: const NanoBadge('Actual', kind: BadgeKind.info, dot: false),
      onTap: widget.onCloseDrawer,
    );
  }

  Widget _buildSavedHistoryList(
    BuildContext context,
    ColorScheme scheme, {
    required List<ChatMessage> currentMessages,
  }) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _historyFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator.adaptive()),
        );
      }
      final archive = snapshot.data ?? const [];
      final currentTitle = currentMessages.isEmpty
          ? ''
          : currentMessages
                .firstWhere(
                  (m) => m.sender == MessageSender.user,
                  orElse: () => currentMessages.first,
                )
                .text
                .trim()
                .toLowerCase();
      final seenTitles = <String>{if (currentTitle.isNotEmpty) currentTitle};
      final filtered = <Map<String, dynamic>>[];
      for (final entry in archive) {
        final norm = (entry['title'] ?? '').toString().trim().toLowerCase();
        if (norm.isEmpty || !seenTitles.add(norm)) continue;
        if (_query.isEmpty || norm.contains(_query)) filtered.add(entry);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHistorySectionHeader(scheme, canClear: archive.isNotEmpty),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                _query.isEmpty
                    ? 'Tus conversaciones guardadas aparecerán aquí al iniciar un nuevo chat.'
                    : 'Sin coincidencias para "$_query".',
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            )
          else
            for (final entry in filtered)
              ListTile(
                dense: true,
                visualDensity: const VisualDensity(vertical: -2),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: Icon(
                  CupertinoIcons.chat_bubble_text,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
                title: Text(
                  (entry['title'] ?? 'Conversación').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
                onTap: () {
                  final rawMsgs = (entry['messages'] as List?) ?? const [];
                  final restored = rawMsgs
                      .whereType<Map>()
                      .map((m) => ChatMessage.fromJson(Map<String, dynamic>.from(m)))
                      .toList(growable: false);
                  widget.onCloseDrawer();
                  if (restored.isNotEmpty) {
                    widget.onRestoreConversation(restored);
                  }
                },
              ),
        ],
      );
    },
  );
}
