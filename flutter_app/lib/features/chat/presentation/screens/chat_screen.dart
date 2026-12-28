import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/services/api_credential_selection.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/widgets/navigation/nano_attach_sheet.dart';
import 'package:nanoai/core/widgets/navigation/nano_contextual_drawer_registry.dart';
import '../widgets/chat_composer_quick_prompts.dart';
import '../widgets/chat_desktop_terminal_pane.dart';
import '../widgets/chat_desktop_scroll_physics.dart';
import '../widgets/chat_messages.dart';
import '../widgets/chat_gpt_drawer.dart';
import '../widgets/chat_live_voice_bar.dart';
import '../widgets/chat_media_modal_helper.dart';
import '../widgets/chat_model_selector_pill.dart';
import '../widgets/nano_siata_radar_sheet.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/features/automation/presentation/widgets/nano_glass_dialog.dart';
import 'package:nanoai/core/widgets/nano_snack_bar.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import 'package:nanoai/core/widgets/live_animations.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/voice/nano_hybrid_stt_service.dart';
import 'package:nanoai/core/services/pdf_report_service.dart';
import '../../nano_everywhere/nano_floating_wrapper.dart';
import '../../nano_everywhere/nano_ai_models.dart';
import '../../application/project_folder_reader.dart';
// Removed unused ai_web_sessions_sheet
import 'package:nanoai/core/services/chat_history_store.dart';
import 'package:nanoai/features/automation/data/media/document_data_analyzer.dart';
import 'package:nanoai/features/automation/engine/business/proposals/pdf_text_extraction_service.dart';
import 'package:nanoai/features/automation/engine/intelligence/ooxml_document_reader.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_action_orchestrator.dart';
import 'package:nanoai/features/automation/engine/voice/orchestration/voice_transcript_rescorer.dart';

/// Pantalla Chat — identidad visual de Inicio (glassmorphism, sin AppBar).
///
/// Los nombres de estado y métodos son los REALES de ChatNotifier:
/// `send(text)`, `stop()`, `refreshEngine()`. El motor nunca se simula:
/// cuando no está disponible, el envío queda desactivado y la UI lo dice.
part 'chat_screen_conversation.part.dart';
part 'chat_screen_attachments.part.dart';
part 'chat_screen_project_attachment.part.dart';
part 'chat_screen_layout.part.dart';
part 'chat_screen_composer.part.dart';
part 'chat_screen_composer_controls.part.dart';
part 'chat_screen_actions.part.dart';
part 'chat_screen_exports.part.dart';
part 'chat_screen_landscape.part.dart';
part 'chat_screen_message_list.part.dart';
part 'chat_screen_dialogs.part.dart';
part 'chat_screen_reading_mode.part.dart';
part 'chat_screen_reading_controls.part.dart';
part 'chat_screen_reading_text.part.dart';
part 'chat_screen_attachments_view.part.dart';
part 'chat_screen_reading_helpers.part.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.startVoiceMode = false,
    this.openTerminalOnStart = false,
    this.initialTerminalCommand,
  });

  /// Inicia automáticamente la conversación continua por voz al abrir desde la barra.
  final bool startVoiceMode;
  /// Abre directamente la terminal integrada dentro del Chat (ej. desde `/chat?terminal=1`).
  final bool openTerminalOnStart;
  /// Comando inicial opcional a despachar en la terminal integrada al abrirla.
  final String? initialTerminalCommand;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _scrollController = ScrollController();
  final _textController = TextEditingController();
  final _focusNode = FocusNode();

  int _dictationEpoch = 0;
  String _dictatedText = '';

  // Voz usa SpeechRecognizer/TTS de Android. Cámara delega en la app del
  // sistema; las fotos y páginas PDF usan OCR local cuando es compatible.
  bool _listening = false;
  StreamSubscription<String>? _partialSub;
  // VOICE-NATURAL-01: conversación continua (hablar ↔ responder ↔ volver a
  // escuchar). _voiceState refleja la máquina de estados REAL del manager;
  // el loop vive en ChatNotifier (la voz es I/O del MISMO send()).
  bool _conversationActive = false;
  bool _isReadingMode = false;
  bool _terminalOpen = false;
  bool _terminalMounted = false;
  bool _streamScrollScheduled = false;
  String? _streamedMessageId;

  /// Alterna la consola integrada montando su árbol PTY únicamente bajo demanda.
  void _toggleTerminal() {
    setState(() {
      _terminalOpen = !_terminalOpen;
      if (_terminalOpen) _terminalMounted = true;
    });
  }

  /// Oculta la consola integrada conservando el estado de su sesión en segundo plano.
  void _closeTerminal() {
    if (_terminalOpen) setState(() => _terminalOpen = false);
  }

  /// Máximo de caracteres de un archivo adjunto que se insertan en el input.
  static const _maxAttachChars = 8000;
  static const _maxAttachBytes = 64 * 1024;

  /// Restaura la vista inicial, registra el drawer contextual y espera al historial.
  @override
  void initState() {
    super.initState();
    _terminalOpen = widget.openTerminalOnStart;
    _terminalMounted = widget.openTerminalOnStart;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Registra post-frame para evitar notifyListeners durante build del árbol padre.
      NanoContextualDrawerRegistry.instance.register(
        NanoContextualDrawerEntry(
          owner: this,
          routePrefix: '/chat',
          builder: (drawerContext, closeDrawer) =>
              _buildChatContextualDrawer(drawerContext, closeDrawer),
        ),
      );
      _scrollToBottom(forceJump: true);
      if (widget.startVoiceMode && !_conversationActive) {
        unawaited(_toggleConversation());
      }
    });
  }

  /// Sincroniza la apertura de terminal o voz cuando el router reutiliza esta instancia.
  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openTerminalOnStart &&
        (!oldWidget.openTerminalOnStart ||
            widget.initialTerminalCommand != oldWidget.initialTerminalCommand)) {
      setState(() {
        _terminalOpen = true;
        _terminalMounted = true;
      });
    }
    if (widget.startVoiceMode && !oldWidget.startVoiceMode && !_conversationActive) {
      unawaited(_toggleConversation());
    }
  }

  /// Libera los borradores, registro de drawer y focos del chat.
  @override
  void dispose() {
    NanoContextualDrawerRegistry.instance.unregister(this);
    ++_dictationEpoch;
    _partialSub?.cancel();
    if (_listening) unawaited(NanoRuntimeApi.instance.cancelVoiceRecognition());
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _buildChatScreen(context);
}
