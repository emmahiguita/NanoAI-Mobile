// bot_test_dialog.dart — Consola de prueba en vivo para agentes de Bot Studio.
// QUÉ HACE: Permite enviar un mensaje o comando real a cualquier [BotDefinition] y ver su
//   respuesta, herramientas ejecutadas y latencia usando [botAgentDispatcherProvider].
// CÓMO FUNCIONA: Construye un [BotEvent] en canal `terminal`, invoca `dispatch(bot, event)`
//   con el LLM enrutado y herramientas RBAC reales, y renderiza el [BotExecutionResult].
// POR QUÉ EXISTE: Cierra el ciclo de creación → prueba en vivo dentro de Bot Studio (< 199 L).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../application/bot/bot_studio_providers.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';
import 'bot_quick_actions_bar.dart';
import 'bot_studio_test_runner.dart';
import 'bot_test_result_card.dart';

/// Modal Liquid Glass para ejecutar pruebas reales sobre un bot desde Bot Studio.
class BotTestDialog extends ConsumerStatefulWidget {
  const BotTestDialog({super.key, required this.bot});

  final BotDefinition bot;

  static Future<void> show(BuildContext context, BotDefinition bot) =>
      showNanoGlassWindow<void>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 460),
        builder: (_) => BotTestDialog(bot: bot),
      );

  @override
  ConsumerState<BotTestDialog> createState() => _BotTestDialogState();
}

class _BotTestDialogState extends ConsumerState<BotTestDialog> {
  final _inputCtrl = TextEditingController();
  final List<Map<String, String>> _history = [];
  BotExecutionResult? _lastResult;
  bool _running = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  /// Envía la instrucción actual al motor real [BotAgentDispatcher] con RBAC activo.
  /// Si [confirmed] es true, reenvía la misma acción con aprobación explícita del dueño.
  Future<void> _runTest({bool confirmed = false}) async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _running) return;
    setState(() => _running = true);
    try {
      final res = await BotStudioTestRunner.run(
        bot: widget.bot,
        text: text,
        lastResult: _lastResult,
        history: _history,
        dispatcher: ref.read(botAgentDispatcherProvider),
        confirmed: confirmed,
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
            if (_history.length > 12) {
              _history.removeRange(0, _history.length - 12);
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _lastResult = BotExecutionResult(
            botId: widget.bot.id,
            eventId: 'err',
            responseMessage: 'Error ejecutando prueba: $e',
            isSuccess: false,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.of(context).viewInsets;
    final res = _lastResult;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, insets.bottom + 14),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Probar · ${widget.bot.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_history.isNotEmpty)
                  IconButton(
                    tooltip: 'Limpiar memoria (${_history.length ~/ 2} turnos)',
                    icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                    onPressed: _running
                        ? null
                        : () => setState(() {
                            _history.clear();
                            _lastResult = null;
                          }),
                  ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              'Lenguaje natural (ReAct) o comandos directos: audit_web:, alpine:, linux:, @buscar, url:',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            BotQuickActionsBar(
              bot: widget.bot,
              running: _running,
              currentInput: _inputCtrl.text,
              lastResult: res,
              onSelectCommand: (cmd, {required autoRun}) {
                _inputCtrl.text = cmd;
                _inputCtrl.selection = TextSelection.collapsed(
                  offset: cmd.length,
                );
                if (autoRun) _runTest();
              },
            ),
            TextField(
              controller: _inputCtrl,
              enabled: !_running,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _runTest(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Ej: Hola o @buscar Flutter',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: IconButton(
                  tooltip: 'Ejecutar prueba',
                  onPressed: _running ? null : _runTest,
                  icon: _running
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.play_arrow_rounded, color: scheme.primary),
                ),
              ),
            ),
            if (res != null) ...[
              const SizedBox(height: 12),
              BotTestResultCard(
                result: res,
                running: _running,
                onConfirm: () => _runTest(confirmed: true),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
