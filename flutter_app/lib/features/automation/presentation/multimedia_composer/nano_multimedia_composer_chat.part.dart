part of 'nano_multimedia_composer.dart';

/// Presenta un borrador de difusión con la misma estructura que una conversación.
extension _NanoMultimediaComposerChat on _NanoMultimediaComposerState {
  /// Mantiene el editor al pie y deja desplazar la pantalla si el teclado reduce el alto.
  Widget _buildChatComposer(BuildContext context, String title) {
    final visual = AutomationVisual.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return MessagingChatScaffold(
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MessagingChatHeaderSurface(
                      child: Row(
                        children: [
                          BackButton(color: visual.textMuted),
                          CircleAvatar(
                            radius: landscape ? 18 : 21,
                            backgroundColor: visual.accent,
                            foregroundColor: visual.onAccent,
                            child: const Icon(
                              Icons.campaign_outlined,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: visual.text,
                                fontFamily: 'Inter',
                                fontSize: landscape ? 15 : 16.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.35,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.history_rounded, size: 21),
                            color: visual.textMuted,
                            tooltip: 'Historial de difusiones',
                            onPressed: () => _openBroadcastHistory(context),
                          ),
                          const MessagingChatZoomButton(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildRecipientBar(),
                          NanoBroadcastRecipientNames(
                            names: _draft.recipients,
                            onRemove: _busy
                                ? null
                                : (name) => _updateDraft(
                                    _draft.copyWith(
                                      recipients: _draft.recipients
                                          .where((r) => r != name)
                                          .toList(),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                MessagingChatComposerSurface(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_draft.hasAttachment) _buildAttachmentPreview(),
                      MessagingChatZoomText(
                        child: TextField(
                          controller: _headlineController,
                          enabled: !_busy,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(
                            color: visual.text,
                            fontWeight: FontWeight.w700,
                          ),
                          cursorColor: visual.accent,
                          decoration: InputDecoration(
                            hintText: 'Título opcional',
                            hintStyle: TextStyle(
                              color: visual.textMuted.withValues(alpha: 0.70),
                              fontWeight: FontWeight.w700,
                            ),
                            isDense: true,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: visual.outline.withValues(alpha: 0.16),
                      ),
                      const SizedBox(height: 6),
                      _buildActions(
                        editor: MessagingChatZoomText(
                          child: MessagingChatMessageField(
                            controller: _textController,
                            enabled: !_busy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openBroadcastHistory(BuildContext context) async {
    await showNanoBroadcastHistorySheet(
      context,
      onStart: (record) => _loadFromHistory(record, autoSend: true),
    );
  }

  void _loadFromHistory(BroadcastHistoryRecord record, {bool autoSend = false}) {
    if (!mounted) return;
    _textController.text = record.text;
    _headlineController.text = record.headline;
    File? file;
    if (record.filePath != null && record.filePath!.isNotEmpty) {
      file = File(record.filePath!);
    }
    _updateDraft(
      _draft.copyWith(
        text: record.text,
        headline: record.headline,
        recipients: record.recipients,
        file: file,
      ),
    );
    if (autoSend) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleSend();
      });
    }
  }
}
