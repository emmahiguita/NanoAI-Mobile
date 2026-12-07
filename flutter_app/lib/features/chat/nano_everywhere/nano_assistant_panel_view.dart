part of 'nano_assistant_panel.dart';

/// Vista adaptable del panel de Nano Everywhere (Material 3 Expressive · Portrait & Landscape).
///
/// QUÉ HACE:
/// Renderiza el asistente flotante adaptándose a orientación vertical (1 columna fluida)
/// u horizontal (2 columnas compactas con [NanoAssistantLandscapeBody]).
///
/// CÓMO FUNCIONA:
/// 1. Envuelve el árbol en `Overlay.wrap` para impedir cajas rojas `"No Overlay"`.
/// 2. Reutiliza los mismos bloques de salida (`feedItems`) y entrada (`composerSection`)
///    en vertical y horizontal evitando duplicar estado (DRY + SRP).
/// 3. En `Chat`, tocar un chip responde al instante (pulsación larga deja borrador editable).
///
/// POR QUÉ EXISTE:
/// Asegura usabilidad profesional en pantallas móviles compactas y rotadas (< 199 líneas).
extension _NanoAssistantPanelView on _NanoAssistantPanelState {
  /// Construye el panel completo con cristal líquido, fuente `Inter` y `Overlay` garantizado.
  Widget _buildPanel(BuildContext context) {
    final controller = widget.controller;
    final screen = MediaQuery.sizeOf(context);
    final isLandscape = screen.width > screen.height;
    final compact = isLandscape || screen.height < 460;
    final colors = Theme.of(context).colorScheme;
    final tool = NanoAssistantTool.fromKey(_activeTool);

    // Cabecera reutilizada en vertical y horizontal.
    final header = NanoAssistantHeader(
      onClose: widget.onDismiss,
      onMinimize: widget.onCollapse,
      compact: compact,
      activity: controller.activity,
      onHistory: widget.showHistory
          ? () {
              final root = AppRouter.rootNavigatorKey.currentContext;
              if (root == null) return;
              widget.onCollapse();
              showAutomationHistory(root);
            }
          : null,
      onExpand: () {
        if (widget.onOpenApp != null) return widget.onOpenApp!();
        widget.onCollapse();
        AppRouter.router.go(_activeTool == 'Chat' ? '/chat' : '/automation');
      },
    );

    final selector = NanoAssistantToolSelector(
      activeTool: _activeTool,
      enabled: !_busy,
      onSelected: _handleToolSelected,
      onOptions: _openWorkspaceMenu,
    );

    final feedItems = _buildFeedChildren(context, controller, compact);
    final composerSection = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.voice case final voice? when _activeTool == 'Chat')
          NanoAssistantConversationControls(voice: voice, busy: _busy),
        _attachmentView(),
        NanoAssistantComposer(
          input: widget.input,
          isListening: controller.activity == NanoActivity.listening,
          audioLevel: widget.audioLevel,
          onVoice: _busy ? null : widget.onVoice,
          onSend: _send,
          onAdd: _pickAttachment,
          onCancel: _cancelAction,
          hintText: _getHint(),
          compact: compact,
          busy: _busy,
          screenReaderMode: _activeTool == 'Pantalla',
          actionLabel: switch (_activeTool) {
            'Chat' => 'Consultar',
            'Pantalla' => 'Leer pantalla',
            'Media' => 'Buscar archivos',
            _ => 'Ejecutar',
          },
        ),
      ],
    );

    return Align(
      heightFactor: 1,
      alignment: Alignment.topCenter,
      child: Material(
        type: MaterialType.transparency,
        child: Overlay.wrap(
          child: NanoGlass(
            radius: compact ? 22 : 28,
            child: AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: isLandscape
                  ? NanoAssistantLandscapeBody(
                      header: header,
                      toolSelector: selector,
                      toolDescription: tool.description,
                      composerSection: composerSection,
                      rightFeedChildren: feedItems,
                    )
                  : SingleChildScrollView(
                      padding: EdgeInsets.all(compact ? 10 : 13),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          header,
                          const SizedBox(height: 8),
                          selector,
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                            child: Text(
                              tool.description,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: colors.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                          ...feedItems,
                          composerSection,
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Construye estado, transcripción, respuestas, opciones para responder y accesos de permisos.
  List<Widget> _buildFeedChildren(BuildContext context, NanoAiController controller, bool compact) {
    final items = <Widget>[];
    if (_busy || controller.status.isNotEmpty) {
      items.add(
        NanoAssistantStatusPill(
          text: _preparing ? 'Comprobando permisos…' : controller.status,
          busy: _busy || _preparing,
          isError: controller.activity == NanoActivity.error,
        ),
      );
    }
    if (widget.voice?.conversation.lastTranscript case final text?
        when widget.voice?.conversation.isActive == true) {
      items.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Te escuché: $text',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontFamily: 'Inter'),
          ),
        ),
      );
    }
    if (controller.detectedMedia.isNotEmpty) items.add(NanoMediaSheet(controller: controller));
    if (controller.answers.isNotEmpty) {
      items.add(NanoAssistantAnswersView(answers: controller.answers, onSpeak: widget.onSpeak));
      items.add(const SizedBox(height: 8));
    }
    if (controller.suggestions.isNotEmpty) {
      items.add(
        NanoAssistantSuggestionChips(
          suggestions: controller.suggestions,
          enabled: !_busy,
          compact: compact,
          onEditDraft: (text) => widget.input.text = text,
          onSelected: (text) {
            widget.input.text = text;
            if (_activeTool == 'Chat' && !_busy) unawaited(_send());
          },
        ),
      );
      items.add(const SizedBox(height: 8));
    }
    if (const ['Auto', 'WhatsApp', 'Pantalla'].contains(_activeTool) && _access.ready != true) {
      items.add(
        NanoAssistantAccessRow(
          showNanoKeyboard: _activeTool == 'WhatsApp',
          onConfigureAccess: _access.configure,
          onOpenKeyboard: _openNanoKeyboardSettings,
        ),
      );
    }
    return items;
  }
}
