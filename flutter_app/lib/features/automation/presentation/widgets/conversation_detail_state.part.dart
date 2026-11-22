part of 'conversation_detail_sheet.dart';

// Estado dueño de editores y solicitud de borrador; dispose libera ambos.
class _ConversationDetailSheetState
    extends ConsumerState<ConversationDetailSheet> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isHumanOwned = false, _busy = false;
  bool _preferWebHistory = true;
  ExecutionBudget? _suggestionBudget;
  String? _statusText;
  List<String> _suggestions = const [];
  late ConversationAgentId _agentId;
  DeviceNotification? _activeNotification;
  bool _attachmentMenuOpen = false;
  List<ConversationMemoryEntry> _liveEntries = const [];
  DeviceNotification? _queuedHistoryNotification;
  bool _historyLoadInProgress = false, _historyReloadRequested = false;
  bool _isRecordingVoiceNote = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;

  void _safeSetState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _isHumanOwned = widget.item.humanOwns;
    _agentId = widget.item.agentId;
    _restoreWhatsAppAutomation();
    if (widget.item.hasPendingReply && widget.item.pendingReplyText != null) {
      _inputController.text = widget.item.pendingReplyText!;
    }
    if (widget.item.pendingSuggestions.isNotEmpty) {
      _suggestions = widget.item.pendingSuggestions;
    }
    _loadLiveHistoryAndCapabilities();
    if (widget.autoOpenAttachments) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAttachmentMenu();
      });
    }
  }

  @override
  void dispose() {
    // Cancela solamente la inferencia pedida por esta hoja, no la de otros chats.
    _suggestionBudget?.cancel();
    _recordingTimer?.cancel();
    if (_isRecordingVoiceNote) {
      NanoRuntimeApi.instance.cancelRecordingAudio();
    }
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(conversationHubVersionProvider);
    // Sincronización reactiva inmediata con el tema global del sistema Nano AI.
    ref.watch(settingsProvider.select((s) => s.themeMode));

    // Un mensaje en otro chat no debe disparar IPC y reconstruir este historial.
    ref.listen(liveNotificationStreamProvider, (_, next) {
      final map = next.valueOrNull;
      if (map == null || map.isEmpty) return;
      final notification = DeviceNotification.fromMap(map);
      if (_notificationMatches(notification)) {
        _loadLiveHistoryAndCapabilities(observed: notification);
      }
    });

    final visual = AutomationVisual.of(context);
    final memoryStore = ref.watch(conversationMemoryStoreProvider);

    final entries = ConversationHistoryResolver.resolve(
      item: widget.item,
      store: memoryStore,
      liveEntries: _liveEntries,
    );

    return MessagingChatScaffold(child: _buildResponsiveBody(visual, entries));
  }
}
