import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/broadcast_contact_lists_provider.dart';
import '../../domain/broadcast_contact_list.dart';
import 'nano_broadcast_list_editor_sheet.dart';
import 'nano_broadcast_save_list_dialog.dart';
import 'nano_whatsapp_safety_sheet.dart';

part 'nano_broadcast_segment_tile.part.dart';

/// QUÉ HACE: Hoja modal para crear, editar, reordenar, combinar, aplicar y eliminar listas.
Future<void> showBroadcastListsSheet(
  BuildContext context, {
  required List<String> currentRecipients,
  required ValueChanged<List<String>> onApplyRecipients,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _BroadcastListsSheetBody(
      currentRecipients: currentRecipients,
      onApplyRecipients: onApplyRecipients,
    ),
  );
}

class _BroadcastListsSheetBody extends ConsumerWidget {
  const _BroadcastListsSheetBody({
    required this.currentRecipients,
    required this.onApplyRecipients,
  });

  final List<String> currentRecipients;
  final ValueChanged<List<String>> onApplyRecipients;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(broadcastContactListsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.folder_fill, color: scheme.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Listas de Difusión (${lists.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Seguridad y Opt-Out',
                onPressed: () => showWhatsAppSafetySheet(context),
                icon: const Icon(Icons.shield_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => showBroadcastListEditorSheet(
                  context,
                  initialRecipients: currentRecipients,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nueva lista'),
              ),
              if (currentRecipients.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _saveCurrent(context, ref),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text('Guardar selección (${currentRecipients.length})'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (lists.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Aún no tienes listas de agrupación.\n'
                'Toca "Nueva lista" para crear un grupo y elegir sus contactos, '
                'o selecciona destinatarios y toca "Guardar selección".',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.56,
              ),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: lists.length,
                onReorder: (oldIndex, newIndex) {
                  HapticFeedback.selectionClick();
                  ref
                      .read(broadcastContactListsProvider.notifier)
                      .reorderLists(oldIndex, newIndex);
                },
                itemBuilder: (ctx, i) {
                  final item = lists[i];
                  return Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SegmentTile(
                      index: i,
                      list: item,
                      hasCurrentSelection: currentRecipients.isNotEmpty,
                      onReplace: () {
                        HapticFeedback.selectionClick();
                        onApplyRecipients(item.recipients);
                        Navigator.of(context).pop();
                      },
                      onMerge: () {
                        HapticFeedback.selectionClick();
                        final merged = <String>{
                          ...currentRecipients,
                          ...item.recipients,
                        }.toList();
                        onApplyRecipients(merged);
                        Navigator.of(context).pop();
                      },
                      onEditMembers: () => showBroadcastListEditorSheet(
                        context,
                        existing: item,
                      ),
                      onUpdateWithCurrent: () => ref
                          .read(broadcastContactListsProvider.notifier)
                          .saveList(
                            id: item.id,
                            name: item.name,
                            recipients: currentRecipients,
                          ),
                      onRename: () => _renameBroadcastList(context, ref, item),
                      onDelete: () => _confirmDeleteBroadcastList(context, ref, item),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveCurrent(BuildContext context, WidgetRef ref) async {
    final name = await showBroadcastListNameDialog(
      context,
      recipientCount: currentRecipients.length,
    );
    if (name == null) return;
    await ref
        .read(broadcastContactListsProvider.notifier)
        .saveList(name: name, recipients: currentRecipients);
  }
}
