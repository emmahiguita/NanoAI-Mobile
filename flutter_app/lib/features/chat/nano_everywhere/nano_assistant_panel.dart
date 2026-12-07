library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/router/app_router.dart';
import '../../automation/application/automation_access_controller.dart';
import '../../automation/presentation/widgets/automation_history_panel.dart';
import 'package:flutter/material.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart';
import 'nano_assistant_composer.dart';
import 'nano_assistant_landscape_body.dart';
import 'nano_assistant_panel_components.dart';
import 'nano_assistant_panel_sections.dart';
import 'nano_glass.dart';
import 'nano_prepared_attachment.dart';
import 'nano_attachment_commands.dart';
import 'nano_action_input.dart';
import 'nano_input_fallback.dart';
import '../../automation/presentation/widgets/automation_attachment_picker.dart';
import '../../automation/presentation/widgets/automation_input_attachment.dart';
import '../../automation/presentation/widgets/automation_input_menu.dart';
import 'nano_assistant_tools.dart';
import 'nano_assistant_tool_selector.dart';
import '../../automation/presentation/widgets/whatsapp_automation_menu.dart';
import '../../automation/presentation/multimedia_composer/whatsapp_message_composer.dart';
import 'nano_assistant_voice.dart';
import 'nano_assistant_conversation_controls.dart';
import 'nano_media_sheet.dart';
part 'nano_assistant_workspace_menu.dart';
part 'nano_assistant_panel_actions.dart';
part 'nano_assistant_attachments.dart';
part 'nano_assistant_panel_view.dart';

class NanoAssistantPanel extends StatefulWidget {
  const NanoAssistantPanel({
    super.key,
    required this.controller,
    required this.input,
    required this.audioLevel,
    this.onVoice,
    this.voice,
    this.onSpeak,
    required this.onCollapse,
    required this.onDismiss,
    this.onCollapseForAction,
    this.onOpenApp,
    this.onOpenBroadcast,
    this.showHistory = true,
  });

  final NanoAiController controller;
  final TextEditingController input;
  final ValueListenable<double> audioLevel;
  final VoidCallback? onVoice;
  final NanoAssistantVoice? voice;
  final ValueChanged<String>? onSpeak;
  final VoidCallback onCollapse;

  /// Permite esperar a que Android retire la ventana antes de leer otra app.
  final Future<void> Function()? onCollapseForAction;
  final VoidCallback onDismiss;
  final VoidCallback? onOpenApp;

  /// El overlay Android entrega el compositor a la actividad con canal de envio.
  final Future<void> Function()? onOpenBroadcast;

  /// Habilita el historial en superficies con el espacio de la app.
  final bool showHistory;

  @override
  State<NanoAssistantPanel> createState() => _NanoAssistantPanelState();
}

class _NanoAssistantPanelState extends State<NanoAssistantPanel> {
  late String _activeTool;
  final _access = AutomationAccessController();
  bool _preparing = false;
  bool _pickingAttachment = false;
  bool _preparationCancelled = false;

  // Cancela también la comprobación de permisos anterior al despacho.
  void _cancelAction() {
    final conversation = widget.voice?.conversation;
    if (conversation?.isActive == true) {
      unawaited(conversation!.stop());
      return;
    }
    _preparationCancelled = true;
    widget.controller.cancel();
  }

  bool get _busy =>
      widget.voice?.conversation.isActive == true ||
      _preparing ||
      _pickingAttachment ||
      widget.controller.isBusy &&
          widget.controller.activity != NanoActivity.listening ||
      const {
        NanoActivity.thinking,
        NanoActivity.acting,
        NanoActivity.comparing,
        NanoActivity.debating,
      }.contains(widget.controller.activity);
  @override
  void initState() {
    super.initState();
    _activeTool = widget.controller.panelTool;
    _access.addListener(_refreshAccess);
    unawaited(_access.refresh());
  }

  /// Sincroniza la herramienta activa si el controlador cambia desde fuera.
  @override
  void didUpdateWidget(covariant NanoAssistantPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller.panelTool != _activeTool) {
      _activeTool = widget.controller.panelTool;
    }
  }

  void _setPreparing(bool value) {
    if (mounted) setState(() => _preparing = value);
  }

  void _selectTool(String value) => setState(() => _activeTool = value);
  void _refreshAccess() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _access.removeListener(_refreshAccess);
    _access.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    if (voice == null) return _buildPanel(context);
    return ListenableBuilder(
      listenable: voice.conversation,
      builder: (context, _) => _buildPanel(context),
    );
  }
}
