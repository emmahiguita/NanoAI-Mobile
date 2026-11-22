part of 'conversation_detail_sheet.dart';

/// Distribuye la cabecera y el historial según el ancho y el espacio del teclado.
extension ConversationDetailResponsiveBody on _ConversationDetailSheetState {
  /// Construye el cuerpo adaptable según orientación y espacio disponible.
  Widget _buildResponsiveBody(
    AutomationVisualPalette visual,
    List<ConversationMemoryEntry> entries,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final useRail = width >= 620 * scale && width > height && height >= 180;
        final header = _conversationHeader(visual);

        if (!useRail) {
          return _buildChatColumn(visual, entries, header: header);
        }

        final railWidth = (width * 0.34).clamp(240.0, 300.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: railWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(
                    alpha: visual.isDark ? 0.12 : 0.03,
                  ),
                  border: Border(
                    right: BorderSide(
                      color: visual.textMuted.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: header,
                ),
              ),
            ),
            Expanded(child: _buildChatColumn(visual, entries)),
          ],
        );
      },
    );
  }

  /// Conserva Atrás y los controles tanto en columna como en el panel lateral.
  Widget _conversationHeader(AutomationVisualPalette visual) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _buildHeader(visual),
      _buildControlBar(visual),
      _buildCapabilityBadge(visual),
      _buildStatus(visual),
    ],
  );

  /// El historial conserva espacio. Cabecera y compositor pueden desplazarse
  /// dentro de sus propios límites cuando el teclado o el texto los agrandan.
  Widget _buildChatColumn(
    AutomationVisualPalette visual,
    List<ConversationMemoryEntry> entries, {
    Widget? header,
  }) => NanoViewportColumn(
    header: header,
    body: _buildMessageList(visual, entries),
    footer: _hasWhatsAppWebConversation()
        ? null
        : _buildBottomActionBar(visual),
  );

  bool _hasWhatsAppWebConversation() => _preferWebHistory && _hasWebSource;

  Widget _buildStatus(AutomationVisualPalette visual) {
    final status = _statusText;
    if (status == null || status.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Text(
        status,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: visual.accent, fontSize: 11),
      ),
    );
  }

  /// Renderiza la lista de mensajes desde la fuente activa (Web, SQLite o memoria).
  Widget _buildMessageList(
    AutomationVisualPalette visual,
    List<ConversationMemoryEntry> entries,
  ) {
    final aliases = {
      widget.item.conversationId,
      ...widget.item.conversationAliases,
    };
    final webAlias = aliases.where((id) => id.startsWith('waweb:')).firstOrNull;
    if (webAlias != null && _preferWebHistory) {
      return WhatsAppWebHistoryView(
        key: ValueKey(webAlias),
        title: widget.item.displayName,
        alias: webAlias,
        bubble: (entry) => _buildChatBubble(
          entry,
          entry.kind == ConversationMemoryEntryKind.inbound,
          visual,
        ),
      );
    }
    final historyId = _historyIdForConversation();
    if (historyId != null) {
      return NotificationHistoryView(
        key: ValueKey(historyId),
        historyId: historyId,
        fallback: entries,
        bubble: (entry) => _buildChatBubble(
          entry,
          entry.kind == ConversationMemoryEntryKind.inbound,
          visual,
        ),
      );
    }
    // Esta ruta no usa el archivo paginado y reconcilia su propia evidencia.
    final visibleEntries = OutboundHistoryReconciliation.collapse(entries);
    if (visibleEntries.isEmpty) return _buildFallbackLastMessage(visual);
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: visibleEntries.length,
      itemBuilder: (context, index) {
        final entry = visibleEntries[visibleEntries.length - 1 - index];
        final isSelf =
            entry.kind == ConversationMemoryEntryKind.outboundVerified ||
            entry.kind == ConversationMemoryEntryKind.outboundDispatched ||
            entry.kind == ConversationMemoryEntryKind.outboundObservedManual ||
            entry.kind == ConversationMemoryEntryKind.effectUnknown;
        return _buildChatBubble(entry, !isSelf, visual);
      },
    );
  }
}
