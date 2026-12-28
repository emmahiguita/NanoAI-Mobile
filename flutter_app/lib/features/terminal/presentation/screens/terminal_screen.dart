import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import '../../../automation/engine/agent_dependencies.dart';
import '../../../automation/engine/skills/prompt_skill_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import 'package:nanoai/core/providers/chat_provider.dart';
import '../../../account/presentation/google_account_provider.dart';
import '../../agy_session_helper.dart';
import '../widgets/terminal_command_bar.dart';
import 'package:nanoai/features/terminal/terminal_core.dart';
import '../widgets/terminal_session_item.dart';
import '../widgets/terminal_top_bar.dart';
import '../widgets/terminal_view_box.dart';

part 'terminal_screen_sessions.dart';
part 'terminal_screen_layout.dart';
part 'terminal_screen_command_editor.part.dart';

/// Terminal con sesiones PTY preservadas y un editor propio para la pestaña activa.
/// Conecta directamente al cliente enrutado (`RoutedLlmEngineClient`) de `runtimeEngineProvider`
/// para que los comandos `ai` e `infer` funcionen con LiteRT-LM, GGUF, MNN y PC/LAN (AUD-P0-02).
class TerminalTabScreen extends ConsumerStatefulWidget {
  final String? initialCommand;
  /// Activa modo embebido dentro de Chat (sin doble cabecera).
  final bool embedded;
  /// Callback para regresar al hilo de Chat cuando se monta en pantalla completa móvil.
  final VoidCallback? onEmbeddedBack;
  /// Acciones adicionales a la derecha de la barra de pestañas en modo embebido (ej. SQLite, cerrar panel).
  final Widget? embeddedTrailing;
  const TerminalTabScreen({
    super.key,
    this.initialCommand,
    this.embedded = false,
    this.onEmbeddedBack,
    this.embeddedTrailing,
  });

  @override
  ConsumerState<TerminalTabScreen> createState() => _TerminalTabScreenState();
}

class _TerminalTabScreenState extends ConsumerState<TerminalTabScreen>
    with WidgetsBindingObserver {
  int _active = 0;
  bool _routeVisible = true;
  bool _foreground = true;
  bool _visibilityPending = false;
  bool _activePty = false;
  final _sessions = <TerminalSessionItem>[];
  int? _initialSessionId;
  int _nextId = 0;

  final _commandController = TextEditingController();
  final _commandFocusNode = FocusNode();
  final _drafts = <int, TextEditingValue>{};
  final bool _isSquareMode = false;
  final bool _directInput = false;
  final _history = <String>[];
  int _historyIndex = -1;
  String _savedDraft = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSessions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final acc = ref.read(googleAccountProvider);
      if (acc.isConnected && acc.email.trim().isNotEmpty) {
        AgySessionHelper.syncGoogleAccountSession(
          email: acc.email,
          displayName: acc.displayName,
        );
      }
    });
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

  /// El editor físico sigue siendo uno y cada PTY conserva su propio borrador.
  void _update(VoidCallback change) {
    if (!mounted) return;
    setState(() {
      final previous = _sessions.isEmpty ? null : _sessions[_active].id;
      change();
      final current = _sessions.isEmpty ? null : _sessions[_active].id;
      if (previous == null || current == previous) return;
      if (_sessions.any((session) => session.id == previous)) {
        _drafts[previous] = _commandController.value.copyWith(
          composing: TextRange.empty,
        );
      }
      _commandController.value =
          _drafts.remove(current) ?? const TextEditingValue();
    });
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
