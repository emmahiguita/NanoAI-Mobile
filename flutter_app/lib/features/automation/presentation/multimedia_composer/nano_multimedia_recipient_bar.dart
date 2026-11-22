import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/broadcast_contact_lists_provider.dart';
import 'nano_broadcast_lists_sheet.dart';
import 'nano_broadcast_save_list_dialog.dart';
import 'nano_multimedia_contact_picker_sheet.dart';
import '../../../../core/widgets/nano_anchored_popover.dart';

/// QUÉ HACE: Selector de destinatarios y listas segmentadas para difusión masiva.
///
/// CÓMO FUNCIONA:
/// - Mantiene el menú anclado de selección individual/lote (`Elegir destinatarios`).
/// - Añade acceso directo a listas segmentadas guardadas (`Listas`), guardado rápido
///   en 1 toque cuando hay contactos elegidos y chips horizontales de cambio rápido.
///
/// POR QUÉ:
/// - Permite organizar difusiones por segmento (Clientes, Equipo, Proveedores) sin
///   perder la selección manual (< 170 líneas).
class NanoMultimediaRecipientBar extends ConsumerStatefulWidget {
  const NanoMultimediaRecipientBar({
    super.key,
    required this.recipients,
    required this.onRecipientsChanged,
    this.compact = false,
    this.enabled = true,
  });
  final List<String> recipients;
  final ValueChanged<List<String>> onRecipientsChanged;
  final bool compact;
  final bool enabled;

  @override
  ConsumerState<NanoMultimediaRecipientBar> createState() =>
      _NanoMultimediaRecipientBarState();
}

class _NanoMultimediaRecipientBarState
    extends ConsumerState<NanoMultimediaRecipientBar> {
  bool _open = false;

  void _onToggle(String name) {
    if (!mounted) return;
    final next = List<String>.from(widget.recipients);
    next.contains(name) ? next.remove(name) : next.add(name);
    widget.onRecipientsChanged(next);
  }

  Future<void> _openMenu(BuildContext anchorContext) async {
    if (_open || !widget.enabled) return;
    HapticFeedback.selectionClick();
    setState(() => _open = true);
    var closing = false;
    try {
      await showNanoAnchoredPopover<void>(
        anchorContext: anchorContext,
        label: 'Destinatarios',
        maxWidth: 280,
        builder: (menuContext) => RecipientPickerMenu(
          selected: widget.recipients,
          onToggle: _onToggle,
          onSelectionChanged: (value) {
            if (mounted) widget.onRecipientsChanged(value);
          },
          onClose: () {
            if (closing ||
                !menuContext.mounted ||
                ModalRoute.of(menuContext)?.isCurrent != true) {
              return;
            }
            closing = true;
            Navigator.of(menuContext, rootNavigator: true).pop();
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  Future<void> _saveCurrentAsList() async {
    if (!widget.enabled || widget.recipients.isEmpty) return;
    HapticFeedback.selectionClick();
    final name = await showBroadcastListNameDialog(context, recipientCount: widget.recipients.length);
    if (name == null || !mounted) return;
    await ref
        .read(broadcastContactListsProvider.notifier)
        .saveList(name: name, recipients: widget.recipients);
  }

  @override
  Widget build(BuildContext context) {
    final savedLists = ref.watch(broadcastContactListsProvider);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Builder(
            builder: (anchorContext) => Row(
              children: [
                Text('Para:', style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(width: 4),
                Expanded(
                  child: TextButton.icon(
                    onPressed: _open || !widget.enabled
                        ? null
                        : () => _openMenu(anchorContext),
                    icon: const Icon(Icons.people_outline_rounded, size: 18),
                    label: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.recipients.isEmpty
                            ? 'Elegir destinatarios'
                            : '${widget.recipients.length} destinatarios',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 40),
                    ),
                  ),
                ),
                if (widget.recipients.isNotEmpty)
                  IconButton(
                    tooltip: 'Guardar como lista segmentada',
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.enabled ? _saveCurrentAsList : null,
                    icon: const Icon(Icons.bookmark_add_outlined, size: 19),
                  ),
                TextButton.icon(
                  onPressed: widget.enabled
                      ? () => showBroadcastListsSheet(
                          context,
                          currentRecipients: widget.recipients,
                          onApplyRecipients: widget.onRecipientsChanged,
                        )
                      : null,
                  icon: const Icon(CupertinoIcons.folder, size: 16),
                  label: Text(
                    savedLists.isEmpty
                        ? 'Listas'
                        : 'Listas (${savedLists.length})',
                    maxLines: 1,
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 40),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          if (savedLists.isNotEmpty)
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: savedLists.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (ctx, i) {
                  final list = savedLists[i];
                  final currentSet = widget.recipients.toSet();
                  final isActive = list.recipients.isNotEmpty &&
                      currentSet.length == list.recipients.length &&
                      list.recipients.every(currentSet.contains);
                  return ChoiceChip(
                    selected: isActive,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    avatar: const Icon(CupertinoIcons.person_2_fill, size: 13),
                    label: Text(
                      '${list.name} (${list.recipients.length})',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    onSelected: widget.enabled
                        ? (_) {
                            HapticFeedback.selectionClick();
                            widget.onRecipientsChanged(isActive ? const [] : list.recipients);
                          }
                        : null,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
