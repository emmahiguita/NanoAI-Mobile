/// Archivo local verificado primero, con la vista original Web disponible.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../engine/messaging/conversation_memory.dart';
import '../../application/visible_whatsapp_history_sync.dart';
import 'saved_whatsapp_history_view.dart';
import '../../engine/web_bridge/whatsapp_web_bridge_controller.dart';
import '../../engine/web_bridge/whatsapp_web_readiness.dart';
import '../whatsapp_web/whatsapp_web_adapter.dart';
import '../whatsapp_web/whatsapp_web_chat_request.dart';
import '../whatsapp_web/whatsapp_web_session_ownership.dart';
import '../whatsapp_web/widgets/whatsapp_web_view_container.dart';

part 'whatsapp_web_history_view_loader.part.dart';

class WhatsAppWebHistoryView extends StatefulWidget {
  final String title, alias;
  final Widget Function(ConversationMemoryEntry) bubble;

  const WhatsAppWebHistoryView({
    super.key,
    required this.title,
    required this.alias,
    required this.bubble,
  });

  @override
  State<WhatsAppWebHistoryView> createState() => _WhatsAppWebHistoryViewState();
}

class _WhatsAppWebHistoryViewState extends State<WhatsAppWebHistoryView> {
  final _adapter = WhatsAppWebAdapter();
  InAppWebViewController? _controller;
  bool _preparing = false, _opening = false, _ready = false;
  bool _probing = false;
  bool _showWeb = false, _forceSaved = false;
  bool _ownershipReady = false;
  late final _sync = VisibleWhatsAppHistorySync(
    title: widget.title,
    alias: widget.alias,
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    // Reclama titularidad visible y espera un cuadro para que el host en segundo plano ceda el KeepAlive.
    WhatsAppWebSessionOwnership.acquireForeground();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ownershipReady = true);
    });
  }

  @override
  void dispose() {
    _sync.dispose();
    unawaited(_adapter.suspendDomObserver().catchError((Object _) {}));
    _adapter.detachController();
    _controller = null;
    if (!WhatsAppWebSessionOwnership.supportsKeepAlive) {
      whatsAppWebBridgeController.detachController();
    }
    WhatsAppWebSessionOwnership.releaseForeground();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_ownershipReady)
          WhatsAppWebViewContainer(
            key: ValueKey('wa-hist-${WhatsAppWebSessionOwnership.generation}'),
            keepAlive: WhatsAppWebSessionOwnership.effectiveKeepAlive,
            hasCreatedPersistentWebView:
                WhatsAppWebSessionOwnership.effectiveCreated,
            onWebViewCreated: (controller) {
              if (WhatsAppWebSessionOwnership.supportsKeepAlive) {
                WhatsAppWebSessionOwnership.created = true;
              }
              _controller = controller;
              _adapter.attachController(controller);
              whatsAppWebBridgeController.attachController(controller);
              unawaited(_tryEarlyPreparation(controller));
            },
            onLoadStop: (controller, url) {
              unawaited(_prepare(controller, url?.toString()));
            },
            onProgressChanged: (progress) {
              final controller = _controller;
              if (progress >= 40 && controller != null) {
                unawaited(_tryEarlyPreparation(controller));
              }
            },
            onRendererLost: () {
              WhatsAppWebSessionOwnership.resetAfterRendererCrash();
              _controller = null;
              _ready = false;
              _preparing = false;
              if (mounted) setState(() => _error = null);
            },
          ),
        if (!_showWeb || !_ready)
          SavedWhatsAppHistoryView(
            alias: widget.alias,
            bubble: widget.bubble,
            revision: _sync.revision,
            ready: _ready,
            autoOpenWebIfEmpty: !_forceSaved,
            error: _error,
            onWeb: () => setState(() => _showWeb = true),
            onRetry: () {
              final controller = _controller;
              if (controller != null) {
                unawaited(_prepare(controller, WhatsAppWebAdapter.entryUrl));
              }
            },
          ),
        if (_showWeb && _ready)
          Positioned(
            top: 4,
            right: 4,
            child: FilledButton.tonal(
              onPressed: () => setState(() {
                _showWeb = false;
                _forceSaved = true;
              }),
              child: const Text('Guardados'),
            ),
          ),
      ],
    );
  }
}
