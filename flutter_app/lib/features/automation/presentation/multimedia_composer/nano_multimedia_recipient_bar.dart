import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nano_multimedia_contact_picker_sheet.dart';
import '../../../../core/widgets/nano_anchored_popover.dart';

/// Un unico activador abre el menu real de destinatarios junto al compositor.
class NanoMultimediaRecipientBar extends StatefulWidget {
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
  State<NanoMultimediaRecipientBar> createState() =>
      _NanoMultimediaRecipientBarState();
}

class _NanoMultimediaRecipientBarState
    extends State<NanoMultimediaRecipientBar> {
  bool _open = false;

  /// Conserva la seleccion multiple; preparar destinatarios no envia mensajes.
  void _onToggle(String name) {
    if (!mounted) return;
    final next = List<String>.from(widget.recipients);
    next.contains(name) ? next.remove(name) : next.add(name);
    widget.onRecipientsChanged(next);
  }

  /// El popover conserva su ruta al cambiar el teclado; una apertura tiene un propietario.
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

  /// Presenta un resumen compacto sin repetir todos los contactos sobre el editor.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Builder(
        builder: (anchorContext) => Row(
          children: [
            Text('Para:', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(width: 4),
            Flexible(
              child: TextButton.icon(
                onPressed: _open || !widget.enabled
                    ? null
                    : () => _openMenu(anchorContext),
                icon: const Icon(Icons.people_outline_rounded, size: 18),
                label: Text(
                  widget.recipients.isEmpty
                      ? 'Elegir destinatarios'
                      : '${widget.recipients.length} destinatarios',
                ),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
            ),
            Icon(
              _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
