part of 'conversation_detail_sheet.dart';

/// Carga el historial observable de la notificación activa sin duplicar mensajes.
extension ConversationDetailLiveHistory on _ConversationDetailSheetState {
  Future<void> _loadLiveHistoryAndCapabilities({
    DeviceNotification? observed,
  }) async {
    // Un callback ya encolado puede ejecutarse después de cerrar la hoja.
    if (!mounted) return;
    // Dos streams pueden invalidar a la vez. Se serializa la lectura y se
    // conserva una sola recarga pendiente para no crear futuros huérfanos.
    if (_historyLoadInProgress) {
      _queuedHistoryNotification = observed ?? _queuedHistoryNotification;
      _historyReloadRequested = true;
      return;
    }
    _historyLoadInProgress = true;
    try {
      do {
        _historyReloadRequested = false;
        await _refreshLiveHistory(observed: observed);
        observed = _queuedHistoryNotification;
        _queuedHistoryNotification = null;
      } while (_historyReloadRequested && mounted);
    } catch (error) {
      debugPrint('[conversation-detail] historial no disponible: $error');
      // Un fallo de SQLite/IPC no se presenta como si el chat estuviera vacío.
      if (mounted) {
        setState(
          () => _statusText =
              'No se pudo leer el historial local. Reintenta al abrir el chat.',
        );
      }
    } finally {
      _historyLoadInProgress = false;
    }
  }

  /// Combina evidencia activa y SQLite bajo la identidad exacta del chat.
  Future<void> _refreshLiveHistory({DeviceNotification? observed}) async {
    final executor = ref.read(notificationExecutorProvider);
    final matches = _findAllMatchingNotifications(
      observed == null ? await executor.list(limit: 50) : [observed],
    );
    if (!mounted) return;

    // Una conversación archivada puede no tener notificación activa; por eso
    // el historial persistente se carga aunque Android no exponga ninguna.
    final replyable =
        matches.where((n) => n.canReply).firstOrNull ?? matches.firstOrNull;
    // Una actualización incremental no borra eventos observados anteriormente.
    final entries = observed == null
        ? await _readCanonicalHistory()
        : [..._liveEntries];
    if (!mounted) return;
    final seen = entries
        .map(
          (entry) =>
              '${entry.atMs}_${entry.kind == ConversationMemoryEntryKind.inbound ? 'in' : 'out'}_${entry.text}',
        )
        .toSet();
    for (final matched in matches) {
      for (final message in matched.rawMessages) {
        final text = (message['messageText'] ?? message['text'] ?? '')
            .toString()
            .trim();
        if (text.isEmpty) continue;
        final isSelf = message['isSelf'] == true;
        final sender =
            (message['sender'] ?? (isSelf ? 'Tú' : widget.item.displayName))
                .toString();
        final atMs = message['messageTimestamp'] is num
            ? (message['messageTimestamp'] as num).toInt()
            : matched.postedAt.millisecondsSinceEpoch;
        if (seen.add('${atMs}_${isSelf ? 'out' : 'in'}_$text')) {
          entries.add(
            ConversationMemoryEntry(
              kind: isSelf
                  ? ConversationMemoryEntryKind.outboundObservedManual
                  : ConversationMemoryEntryKind.inbound,
              text: text,
              sender: sender,
              atMs: atMs,
            ),
          );
        }
      }

      final mainText =
          (matched.messageText.isNotEmpty ? matched.messageText : matched.text)
              .trim();
      final atMs = matched.messageTimestamp > 0
          ? matched.messageTimestamp
          : matched.postedAt.millisecondsSinceEpoch;
      // El texto del contenedor puede ser un resumen de MessagingStyle.
      // Si hay mensajes individuales, esas filas son la fuente del historial.
      if (mainText.isNotEmpty &&
          matched.rawMessages.isEmpty &&
          seen.add('${atMs}_in_$mainText')) {
        entries.add(
          ConversationMemoryEntry(
            kind: ConversationMemoryEntryKind.inbound,
            text: mainText,
            sender: matched.sender.isNotEmpty
                ? matched.sender
                : widget.item.displayName,
            atMs: atMs,
          ),
        );
      }
    }

    // NotificationHistoryView es el único lector paginado del archivo Android.

    final itemLastMsg = widget.item.lastMessage.trim();
    final isPhone = RegExp(r'^\+?[0-9\s\-]+$').hasMatch(itemLastMsg);
    final itemKey = '${widget.item.lastAtMs}_$itemLastMsg';
    // Web entrega resúmenes, no evidencia de emisor/fecha para una burbuja.
    final isWeb = {
      widget.item.conversationId,
      ...widget.item.conversationAliases,
    }.any((id) => id.startsWith('waweb:'));
    final alreadyObserved = entries.any(
      (entry) =>
          entry.atMs == widget.item.lastAtMs && entry.text == itemLastMsg,
    );
    if (!isWeb &&
        !alreadyObserved &&
        !LocalAttachmentHistory.hasLegacyPath(itemLastMsg) &&
        itemLastMsg.isNotEmpty &&
        !isPhone &&
        seen.add(itemKey)) {
      entries.add(
        ConversationMemoryEntry(
          // El emisor del resumen evita pintar como ajeno un mensaje de "Tú".
          kind: widget.item.lastSender?.trim().toLowerCase() == 'tú'
              ? ConversationMemoryEntryKind.outboundObservedManual
              : ConversationMemoryEntryKind.inbound,
          text: itemLastMsg,
          sender: widget.item.lastSender?.trim().isNotEmpty == true
              ? widget.item.lastSender!.trim()
              : widget.item.displayName,
          atMs: widget.item.lastAtMs,
        ),
      );
    }
    entries.sort((a, b) => a.atMs.compareTo(b.atMs));
    if (!mounted) return;
    setState(() {
      _activeNotification = replyable;
      _liveEntries = entries;
    });
  }

  /// Recupera mensajes aunque Android ya haya retirado la notificación.
  Future<List<ConversationMemoryEntry>> _readCanonicalHistory() async {
    final id = canonicalConversationId(widget.item.conversationId);
    if (id.isEmpty) return [];
    try {
      final rows = await canonicalMessageStore
          .list(id, limit: 60)
          .timeout(const Duration(milliseconds: 1200));
      return [
        for (final row in rows)
          if (row.conversationId == id)
            if (CanonicalPromptMemory.toObservedEntry(row) case final entry?)
              entry,
      ];
    } on Exception catch (error) {
      debugPrint('[mensajeria:historial] SQLite: ${error.runtimeType}');
      return [];
    }
  }

  // Acepta ambas formas porque el deduplicador puede conservar cualquiera.
  String? _historyIdForConversation() {
    final identities = {
      widget.item.conversationId,
      ...widget.item.conversationAliases,
    };
    for (final identity in identities) {
      for (final prefix in const ['notification-history:', 'history:']) {
        if (identity.startsWith(prefix)) {
          final id = identity.substring(prefix.length);
          if (RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) return id;
        }
      }
    }
    return null;
  }
}
