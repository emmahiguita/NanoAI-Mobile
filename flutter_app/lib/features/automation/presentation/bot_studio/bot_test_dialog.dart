// bot_test_dialog.dart — Hoja inferior Material 3 Expressive para ejecutar y probar bots.
// QUÉ HACE: Permite operar cualquier [BotDefinition] en 1 toque (cero comandos) o en lenguaje
//   natural, viendo Scorecard visual, herramientas ejecutadas, Scope y exportación PDF/JSON/MD.
// CÓMO FUNCIONA: Presenta un `ModalBottomSheet` M3 con drag handle, cabecera fija, área central
//   desplazable y caja de entrada anclada sobre el teclado (`viewInsets.bottom`) (< 199L SRP).
// POR QUÉ EXISTE: Maximiza espacio útil para reportes largos sin compresión por el teclado.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../application/bot/bot_session_memory_store.dart';
import '../../application/bot/bot_studio_providers.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_cancellation_token.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';
import '../../engine/bot/bot_security_access.dart';
import 'bot_execution_history_sheet.dart';
import 'bot_quick_actions_bar.dart';
import 'bot_security_scope_dialog.dart';
import 'bot_studio_test_runner.dart';
import 'bot_test_result_card.dart';

part 'bot_test_dialog_parts.part.dart';

/// Hoja Material 3 Expressive (`ModalBottomSheet`) para pruebas reales en Bot Studio.
class BotTestDialog extends ConsumerStatefulWidget {
  const BotTestDialog({super.key, required this.bot});

  final BotDefinition bot;

  static Future<void> show(BuildContext context, BotDefinition bot) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 540),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => BotTestDialog(bot: bot),
      );

  @override
  ConsumerState<BotTestDialog> createState() => _BotTestDialogState();
}

class _BotTestDialogState extends ConsumerState<BotTestDialog> {
  static const _studioSessionId = 'bot_studio_console';
  final _inputCtrl = TextEditingController();
  final List<Map<String, String>> _history = [];
  BotExecutionResult? _lastResult;
  BotCancellationToken? _activeToken;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    BotSessionMemoryStore.historyFor(widget.bot.id, _studioSessionId).then((saved) {
      if (mounted && saved.isNotEmpty) setState(() => _history..clear()..addAll(saved));
    });
  }

  @override
  void dispose() {
    _activeToken?.cancel();
    _inputCtrl.dispose();
    super.dispose();
  }

  /// Envía la instrucción actual al motor real [BotAgentDispatcher] con RBAC activo.
  Future<void> _runTest({bool confirmed = false}) async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _running) return;
    final token = BotCancellationToken();
    setState(() { _running = true; _activeToken = token; });
    try {
      final res = await BotStudioTestRunner.run(
        bot: widget.bot,
        text: text,
        lastResult: _lastResult,
        history: _history,
        dispatcher: ref.read(botAgentDispatcherProvider),
        confirmed: confirmed,
        cancelToken: token,
      );
      if (mounted) {
        setState(() {
          _lastResult = res;
          final lower = text.toLowerCase();
          if (!lower.startsWith('clave:') &&
              !lower.startsWith('genclave') &&
              !lower.startsWith('osv:') &&
              !BotLocalCredentials.isSensitive(res)) {
            _history.add({'role': 'user', 'content': text});
            _history.add({'role': 'assistant', 'content': res.responseMessage});
            if (_history.length > 12) _history.removeRange(0, _history.length - 12);
            BotSessionMemoryStore.appendTurn(
              botId: widget.bot.id,
              sessionId: _studioSessionId,
              userText: text,
              assistantText: res.responseMessage,
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _lastResult = BotExecutionResult(
          botId: widget.bot.id,
          eventId: 'err',
          responseMessage: 'Error ejecutando prueba: $e',
          isSuccess: false,
        ));
      }
    } finally {
      if (mounted) setState(() { _running = false; _activeToken = null; });
    }
  }

  void _clearSession() {
    BotSessionMemoryStore.clearSession(widget.bot.id, _studioSessionId);
    setState(() {
      _history.clear();
      _lastResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.of(context).viewInsets;
    final maxH = MediaQuery.of(context).size.height * 0.88;
    final res = _lastResult;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, insets.bottom + 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BotQuickActionsBar(
                      bot: widget.bot,
                      running: _running,
                      currentInput: _inputCtrl.text,
                      lastResult: res,
                      onSelectCommand: (cmd, {required autoRun}) {
                        _inputCtrl.text = cmd;
                        _inputCtrl.selection = TextSelection.collapsed(offset: cmd.length);
                        if (autoRun) _runTest();
                      },
                    ),
                    if (res != null) ...[
                      BotTestResultCard(
                        result: res,
                        running: _running,
                        onConfirm: () => _runTest(confirmed: true),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            _buildInputBar(scheme),
          ],
        ),
      ),
    );
  }
}
