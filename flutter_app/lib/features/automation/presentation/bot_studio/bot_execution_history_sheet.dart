// bot_execution_history_sheet.dart — Hoja de historial y métricas reales de un bot.
//
// QUÉ HACE:
// Muestra las últimas ejecuciones persistidas de un [BotDefinition] (estado OK/Error, canal,
// latencia en ms, herramientas invocadas y resumen) con opción para limpiar el historial.
//
// CÓMO FUNCIONA:
// Escucha [BotExecutionHistoryStore.revision] y filtra entradas por `bot.id`.
//
// POR QUÉ EXISTE:
// Da observabilidad real por bot sin sobrecargar `bot_test_dialog.dart` (< 140 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../application/bot/bot_execution_history_store.dart';
import '../../domain/bot/bot_definition.dart';

/// Modal compacto con métricas e historial reciente de un bot específico.
class BotExecutionHistorySheet extends StatelessWidget {
  const BotExecutionHistorySheet({super.key, required this.bot});

  final BotDefinition bot;

  static Future<void> show(BuildContext context, BotDefinition bot) async {
    await BotExecutionHistoryStore.ensureLoaded();
    if (!context.mounted) return;
    await showNanoGlassWindow<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (_) => BotExecutionHistorySheet(bot: bot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: BotExecutionHistoryStore.revision,
      builder: (context, _, _) {
        final entries = BotExecutionHistoryStore.entriesForBot(bot.id);
        final stats = BotExecutionHistoryStore.statsForBot(bot.id);
        final okPct = stats.total == 0 ? 0 : ((stats.okCount * 100) / stats.total).round();

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Historial · ${bot.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (entries.isNotEmpty)
                    IconButton(
                      tooltip: 'Limpiar historial',
                      icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                      onPressed: () => BotExecutionHistoryStore.clearBot(bot.id),
                    ),
                  const SizedBox(width: 32),
                ],
              ),
              Text(
                stats.total == 0
                    ? 'Aún no hay ejecuciones registradas para este bot.'
                    : '${stats.total} ejecuciones · $okPct% éxito · latencia prom. ${stats.avgMs} ms',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              if (entries.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final r = entries[i];
                      final dt = DateTime.fromMillisecondsSinceEpoch(r.timestampMs);
                      final hh = dt.hour.toString().padLeft(2, '0');
                      final mm = dt.minute.toString().padLeft(2, '0');
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  r.isSuccess ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                                  size: 15,
                                  color: r.isSuccess ? const Color(0xFF22C55E) : cs.error,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    r.promptPreview.isEmpty ? '(sin texto)' : r.promptPreview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text('$hh:$mm · ${r.durationMs}ms', style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                              ],
                            ),
                            if (r.tools.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Tools: ${r.tools.join(', ')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: cs.primary)),
                            ],
                            if (r.summary.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(r.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
