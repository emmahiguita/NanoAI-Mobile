// bot_test_result_card.dart — Tarjeta de resultado verificado para BotTestDialog.
// QUÉ HACE: Muestra el estado (OK, Confirmación requerida o Error), latencia, herramientas
//   ejecutadas, salida seleccionable y botón de aprobación humana cuando la política lo exige.
// CÓMO FUNCIONA: Widget puro sin estado que renderiza [BotExecutionResult] usando tokens M3.
// POR QUÉ EXISTE: Separa la presentación de resultados de la lógica de ejecución (< 200L SRP).
library;

import 'package:flutter/material.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/execution/tool_registry.dart' show PolicyVerdict;

/// Tarjeta Liquid Glass con resultado real y compuerta de confirmación humana.
class BotTestResultCard extends StatelessWidget {
  const BotTestResultCard({
    super.key,
    required this.result,
    required this.running,
    required this.onConfirm,
  });

  final BotExecutionResult result;
  final bool running;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final needsConfirm = result.toolOutcomes.any(
      (o) => o.verdict == PolicyVerdict.needsConfirmation,
    );
    final accent = result.isSuccess
        ? scheme.primary
        : (needsConfirm ? scheme.tertiary : scheme.error);
    final statusLabel = result.isSuccess
        ? 'OK'
        : (needsConfirm ? 'CONFIRMACIÓN REQUERIDA' : 'BLOQUEADO / ERROR');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$statusLabel · ${result.executionDurationMs} ms'
            '${result.executedTools.isEmpty ? "" : " · ${result.executedTools.join(", ")}"}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent),
          ),
          const SizedBox(height: 6),
          SelectableText(
            result.responseMessage,
            style: TextStyle(fontSize: 12.5, height: 1.35, color: scheme.onSurface),
          ),
          if (needsConfirm) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: running ? null : onConfirm,
              icon: const Icon(Icons.verified_user_rounded, size: 16),
              label: const Text('Confirmar y ejecutar'),
            ),
          ],
        ],
      ),
    );
  }
}
