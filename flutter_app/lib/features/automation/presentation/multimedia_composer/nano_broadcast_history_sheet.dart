// nano_broadcast_history_sheet.dart
//
// QUÉ HACE:
// Presenta la hoja modal de historial de difusiones por WhatsApp de Nano.
// Muestra fecha, destinatarios, extracto del mensaje, estado y el botón 'Iniciar'.
//
// CÓMO FUNCIONA:
// - Consume [broadcastHistoryProvider] mediante Riverpod.
// - Sincroniza en caliente el almacenamiento persistente al abrirse con [load].
// - Al pulsar 'Iniciar', invoca [onStart] con el registro seleccionado y cierra la hoja.
//
// POR QUÉ:
// Asegura que las difusiones recién enviadas aparezcan de inmediato (< 150 líneas).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/broadcast_history_provider.dart';
import '../../domain/broadcast_history_record.dart';
import '../automation_visual_theme.dart';

part 'nano_broadcast_history_card.part.dart';

Future<void> showNanoBroadcastHistorySheet(
  BuildContext context, {
  required ValueChanged<BroadcastHistoryRecord> onStart,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _BroadcastHistoryView(onStart: onStart),
  );
}

class _BroadcastHistoryView extends ConsumerStatefulWidget {
  const _BroadcastHistoryView({required this.onStart});
  final ValueChanged<BroadcastHistoryRecord> onStart;

  @override
  ConsumerState<_BroadcastHistoryView> createState() =>
      _BroadcastHistoryViewState();
}

class _BroadcastHistoryViewState extends ConsumerState<_BroadcastHistoryView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(broadcastHistoryProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(broadcastHistoryProvider);
    final visual = AutomationVisual.of(context);
    final isDark = visual.isDark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141923) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHandle(),
          _buildHeader(context, visual),
          const Divider(height: 1),
          Flexible(
            child: history.isEmpty
                ? _buildEmptyState(visual)
                : _buildList(context, history, visual),
          ),
        ],
      ),
    );
  }

  Widget _buildHandle() => Container(
    margin: const EdgeInsets.only(top: 8, bottom: 4),
    width: 36,
    height: 4,
    decoration: BoxDecoration(
      color: Colors.grey.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _buildHeader(BuildContext context, AutomationVisualPalette visual) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          children: [
            Icon(Icons.history_rounded, size: 22, color: visual.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Historial de difusiones',
                style: TextStyle(
                  color: visual.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              color: visual.textMuted,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );

  Widget _buildEmptyState(AutomationVisualPalette visual) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.campaign_outlined, size: 48, color: visual.textMuted),
        const SizedBox(height: 12),
        Text(
          'Sin difusiones recientes',
          style: TextStyle(color: visual.text, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Las campañas enviadas se registrarán aquí.',
          style: TextStyle(color: visual.textMuted, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _buildList(
    BuildContext context,
    List<BroadcastHistoryRecord> list,
    AutomationVisualPalette visual,
  ) => ListView.separated(
    padding: const EdgeInsets.all(16),
    itemCount: list.length,
    separatorBuilder: (_, __) => const SizedBox(height: 12),
    itemBuilder: (ctx, index) => _buildCard(context, list[index], visual),
  );
}
