import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:go_router/go_router.dart';
import '../automation/engine/mcp/nano_phone_mcp_controller.dart';
import '../browser_ai/application/browser_ai_gateway.dart';
import '../browser_ai/application/browser_ai_provider_registry.dart';
import '../browser_ai/application/browser_ai_session_manager.dart';
import '../browser_ai/domain/browser_ai_query.dart';
import '../chat/application/web_ai_turn_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/llm_engine_client.dart';
import '../../core/services/linux_command_line.dart';
import '../../core/services/rootfs_manager.dart';
import '../../core/services/proot_manager.dart';
import '../../core/services/kali_manager.dart';
import '../../core/services/docker_manager.dart';
import '../../core/services/proc_fs.dart';
import '../../core/services/pty_shell.dart';
import '../../core/linux/linux_distribution.dart';
import '../../core/services/hardware_info_service.dart';
import '../../core/services/terminal_dependencies.dart';
import 'agy_account_actions.dart';
import 'agy_gemini_subscription.dart';
import 'agy_session_helper.dart';
import 'agy_bridge_server.dart';
import 'i_bin_executor.dart';
import 'keyboard_mapper.dart';
import 'command_executor.dart';
import 'terminal_session_controller.dart';
import 'command_tagger.dart';
import 'noar_persistence.dart';

import 'noar_panel.dart';
import 'ansi_terminal.dart';
import 'command_dispatcher.dart';
import 'cron_scheduler.dart';
import 'pty_manager.dart';
import 'real_fs_shell.dart';
import 'terminal_types.dart';
import 'terminalservices.dart';
import '../automation/engine/execution/agent_tool_dispatcher.dart';
import 'plugins/system_plugin.dart';
import 'plugins/devops_plugin.dart';
import 'plugins/dashboard_plugin.dart';
import 'plugins/monitor_plugin.dart';
import 'plugins/network_plugin.dart';
import 'plugins/pkg_plugin.dart';
import 'plugins/process_plugin.dart';
import 'plugins/bot_plugin.dart';

import 'presentation/widgets/agy_control_sheet.dart';
import 'presentation/widgets/agy_cli_header.dart';
import 'presentation/widgets/terminal_keys_row.dart';
import 'presentation/widgets/terminal_text_style.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:nanoai/core/widgets/navigation/nano_contextual_drawer_registry.dart';
import '../../core/projects/project_registry.dart';

part 'terminal_operations.dart';
part 'terminal_state_base.dart';
part 'terminal_lifecycle.part.dart';
part 'terminal_shell_init.part.dart';
part 'terminal_registry.part.dart';
part 'terminal_registry_cli.part.dart';
part 'terminal_diagnostics.part.dart';
part 'terminal_inference.part.dart';
part 'terminal_tuning.part.dart';
part 'terminal_parsing.part.dart';
part 'terminal_commands.part.dart';
part 'terminal_pty.part.dart';
part 'terminal_keyboard.part.dart';
part 'terminal_history.part.dart';
part 'terminal_console.part.dart';

class NanoTerminal extends StatefulWidget {
  final int sessionId;
  final String initialCwd;
  final LLMEngineClient? engine;
  final Future<bool> Function()? ensureEngineReady;
  final String? engineModelLabel;
  final void Function(String title)? onTitle;

  /// true = pestaña visible en el IndexedStack. Dirige pause/resume del
  /// polling PTY: solo la pestaña activa consume 20 polls/seg (rate limit).
  final bool visible;
  final bool directInput;
  final TerminalDependencies? deps; // optional override for testing

  /// Comando que se ejecuta una sola vez cuando el shell está listo
  /// (ej: "kali shell" o "agy" desde el hub). Cuando existe,
  /// se suprime el bash PTY automático para que el stream del comando
  /// sea el dueño del terminal.
  final String? initialCommand;
  final FocusNode? focusNode;
  final TextEditingController? commandController;
  final AgentToolDispatcher? toolDispatcher;
  final Future<void> Function()? ensureMcpReady;
  final Future<String> Function(String query)? skillContextSource;
  final ValueChanged<bool>? onPtyChanged;

  const NanoTerminal({
    super.key,
    this.sessionId = 0,
    this.initialCwd = '/home/nanoai',
    this.engine,
    this.ensureEngineReady,
    this.engineModelLabel,
    this.onTitle,
    this.visible = true,
    this.directInput = false,
    this.deps,
    this.initialCommand,
    this.focusNode,
    this.commandController,
    this.toolDispatcher,
    this.ensureMcpReady,
    this.skillContextSource,
    this.onPtyChanged,
  });
  @override
  State<NanoTerminal> createState() => NanoTerminalState();
}

/// Estado público preservado: métodos heredados y recursos con un solo dueño.
class NanoTerminalState extends _TerminalStateBase
    with
        _TerminalCliRegistry,
        _TerminalLifecycle,
        _TerminalShellInit,
        _TerminalRegistry,
        _TerminalDiagnostics,
        _TerminalInference,
        _TerminalTuning,
        _TerminalParsing,
        _TerminalCommands,
        _TerminalPty,
        _TerminalKeyboard,
        _TerminalHistory,
        _TerminalConsole {}
