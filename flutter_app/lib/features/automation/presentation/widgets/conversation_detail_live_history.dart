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
    final byEvent = {for (final entry in entries) entry.eventId: entry};
    final id = canonicalConversationId(widget.item.conversationId);
    if (id.isNotEmpty) {
      for (final matched in matches) {
        for (final row in NotificationCanonicalMapper.map(matched, id)) {
          final entry = _entryWithAttachmentEvidence(row);
          if (entry == null) continue;
          if (!byEvent.containsKey(entry.eventId) ||
              entry.attachments.isNotEmpty) {
            byEvent[entry.eventId] = entry;
          }
        }
      }
    }
    entries
      ..clear()
      ..addAll(byEvent.values);

    final itemLastMsg = widget.item.lastMessage.trim();
    final isPhone = RegExp(r'^\+?[0-9\s\-]+$').hasMatch(itemLastMsg);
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
        !isPhone) {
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
            if (_entryWithAttachmentEvidence(row) case final entry?) entry,
      ];
    } on Exception catch (error) {
      debugPrint('[mensajeria:historial] SQLite: ${error.runtimeType}');
      return [];
    }
  }

  /// Mantiene el cuerpo y los adjuntos por separado al preparar la burbuja.
  /// El contexto del modelo sigue recibiendo únicamente su aviso de adjunto.
  ConversationMemoryEntry? _entryWithAttachmentEvidence(CanonicalMessage row) {
    final entry = CanonicalPromptMemory.toObservedEntry(row);
    if (entry == null) return null;
    final attachments = NotificationAttachmentCodec.fromMetadata(
      row.rawMetadata['messageAttachments'],
    );
    if (attachments.isEmpty) return entry;
    return ConversationMemoryEntry(
      kind: entry.kind,
      text: row.body,
      sender: entry.sender,
      atMs: entry.atMs,
      eventId: entry.eventId,
      attachments: attachments,
    );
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
