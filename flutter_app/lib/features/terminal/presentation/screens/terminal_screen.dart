import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../automation/engine/agent_dependencies.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import '../widgets/terminal_command_bar.dart';
import '../widgets/terminal_package_dialog.dart';
import 'package:nanoai/features/terminal/terminal_core.dart';
import '../widgets/terminal_session_item.dart';
import '../widgets/terminal_top_bar.dart';
import '../widgets/terminal_view_box.dart';

part 'terminal_screen_sessions.dart';
part 'terminal_screen_layout.dart';

/// Terminal con sesiones PTY preservadas y un editor propio para la pestaña activa.
/// Conecta directamente al cliente enrutado (`RoutedLlmEngineClient`) de `runtimeEngineProvider`
/// para que los comandos `ai` e `infer` funcionen con LiteRT-LM, GGUF, MNN y PC/LAN (AUD-P0-02).
class TerminalTabScreen extends ConsumerStatefulWidget {
  final String? initialCommand;
  const TerminalTabScreen({super.key, this.initialCommand});

  @override
  ConsumerState<TerminalTabScreen> createState() => _TerminalTabScreenState();
}

class _TerminalTabScreenState extends ConsumerState<TerminalTabScreen>
    with WidgetsBindingObserver {
  int _active = 0;
  bool _routeVisible = true;
  bool _foreground = true;
  bool _visibilityPending = false;
  final _sessions = <TerminalSessionItem>[];
  int? _initialSessionId;
  int _nextId = 0;

  final _commandController = TextEditingController();
  final _commandFocusNode = FocusNode();
  bool _isSquareMode = false;
  bool _directInput = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSessions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_sessions.isNotEmpty) _saveSessions();
    _commandController.dispose();
    _commandFocusNode.dispose();
    super.dispose();
  }

  // Visibilidad de ruta, pestaña y aplicación deben cumplirse juntas.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = TickerMode.of(context);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _scheduleVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncVisibility();
  }

  void _update(VoidCallback change) {
    if (!mounted) return;
    setState(change);
    _scheduleVisibility();
  }

  // Espera a que las GlobalKeys nuevas estén montadas antes de pausar/reanudar.
  void _scheduleVisibility() {
    if (_visibilityPending) return;
    _visibilityPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityPending = false;
      if (mounted) _syncVisibility();
    });
  }

  void _syncVisibility() {
    for (var i = 0; i < _sessions.length; i++) {
      (_sessions[i].key.currentState as NanoTerminalState?)
          ?.handleLifecycleState(
            _foreground && _routeVisible && i == _active
                ? AppLifecycleState.resumed
                : AppLifecycleState.hidden,
          );
    }
  }

  @override
  Widget build(BuildContext context) => _buildTerminalLayout(context);
}
