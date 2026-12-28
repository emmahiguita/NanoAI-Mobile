// bot_test_result_card.dart — Tarjeta Material 3 de resultado verificado para BotTestDialog.
// QUÉ HACE: Muestra badge semántico (OK, Confirmación o Error), latencia, herramienta ejecutada,
//   botón rápido Copiar, cuerpo desplazable acotado y compuerta de aprobación humana.
// CÓMO FUNCIONA: Widget puro sin estado que renderiza [BotExecutionResult] usando tokens M3.
// POR QUÉ EXISTE: Mejora legibilidad y evita que reportes largos oculten controles (< 115L SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';
import '../../engine/execution/tool_registry.dart' show PolicyVerdict;

/// Tarjeta Material 3 Expressive con resultado real, scroll interno y confirmación humana.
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
    final statusIcon = result.isSuccess
        ? NanoIcons.checkCircleFilled
        : (needsConfirm ? NanoIcons.warning : NanoIcons.error);
    final statusLabel = result.isSuccess
        ? 'OK'
        : (needsConfirm ? 'CONFIRMACIÓN REQUERIDA' : 'BLOQUEADO / ERROR');
    final scorePct = _extractScorePercent(result.responseMessage);
    final canCopy = result.responseMessage.trim().isNotEmpty &&
        !BotLocalCredentials.isSensitive(result);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.28), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$statusLabel · ${result.executionDurationMs} ms'
                  '${result.executedTools.isEmpty ? "" : " · ${result.executedTools.join(", ")}"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent),
                ),
              ),
              if (canCopy)
                IconButton(
                  tooltip: 'Copiar resultado',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  padding: EdgeInsets.zero,
                  icon: Icon(NanoIcons.copy, size: 15, color: accent),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: result.responseMessage));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Resultado copiado al portapapeles'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
            ],
          ),
          if (scorePct != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (scorePct / 100.0).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                      color: scorePct >= 80
                          ? scheme.primary
                          : (scorePct >= 60 ? scheme.tertiary : scheme.error),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${scorePct.round()}/100',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: accent),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(
              child: SelectableText(
                result.responseMessage,
                style: TextStyle(fontSize: 12.2, height: 1.38, color: scheme.onSurface),
              ),
            ),
          ),
          if (needsConfirm) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: running ? null : onConfirm,
              icon: const Icon(NanoIcons.shield, size: 16),
              label: const Text('Confirmar y ejecutar'),
            ),
          ],
        ],
      ),
    );
  }

  /// Extrae un puntaje 0–100 de reportes Scorecard (`Score Global`, `Score Web`, `Efectividad Global`).
  static double? _extractScorePercent(String text) {
    final m = RegExp(
      r'(?:Score Global|Score Web|Puntuación):\s*(\d{1,3})/100|Efectividad Global:\s*(\d{1,3}(?:\.\d+)?)%',
    ).firstMatch(text);
    if (m == null) return null;
    return double.tryParse(m.group(1) ?? m.group(2) ?? '');
  }
}
