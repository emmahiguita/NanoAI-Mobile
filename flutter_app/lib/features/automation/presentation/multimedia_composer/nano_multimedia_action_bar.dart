import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../automation_visual_theme.dart';
import '../../../../core/widgets/nano_anchored_popover.dart';
import 'nano_broadcast_catalog_menu.dart';
import 'nano_broadcast_send_pill.dart';

/// Barra compacta: adjuntos en un unico menu y envio independiente.
class NanoMultimediaActionBar extends StatefulWidget {
  /// Constructor con callbacks individuales para cada tipo de acción.
  const NanoMultimediaActionBar({
    super.key,
    required this.onCamera,
    required this.onPhotos,
    required this.onVideo,
    required this.onAudio,
    required this.onDocument,
    required this.onSend,
    required this.canSend,
    this.busy = false,
    this.compact = false,
    this.editor,
    this.onCatalogItem,
  });

  final VoidCallback onCamera;
  final VoidCallback onPhotos;
  final VoidCallback onVideo;
  final VoidCallback onAudio;
  final VoidCallback onDocument;
  final VoidCallback onSend;
  final bool canSend;
  final bool busy;
  final bool compact;
  final Widget? editor;
  final ValueChanged<Object>? onCatalogItem;

  @override
  State<NanoMultimediaActionBar> createState() =>
      _NanoMultimediaActionBarState();
}

class _NanoMultimediaActionBarState extends State<NanoMultimediaActionBar> {
  bool _menuOpen = false;

  /// Cierra el menu antes de invocar el proveedor nativo; cancelar no borra adjuntos.
  Future<void> _openAttachments(BuildContext anchor) async {
    if (_menuOpen || widget.busy) return;
    setState(() => _menuOpen = true);
    final actions = [
      ('Cámara', Icons.camera_alt_outlined, widget.onCamera),
      ('Fotos', Icons.photo_outlined, widget.onPhotos),
      ('Video', Icons.videocam_outlined, widget.onVideo),
      ('Audio', Icons.mic_none_rounded, widget.onAudio),
      ('Archivos', Icons.attach_file_rounded, widget.onDocument),
    ];
    VoidCallback? selected;
    var closing = false;
    NanoBroadcastCatalog? catalog;
    try {
      selected = await showNanoAnchoredPopover<VoidCallback>(
        anchorContext: anchor,
        label: 'Adjuntar',
        maxWidth: 280,
        builder: (menuContext) => StatefulBuilder(
          builder: (context, setMenuState) {
            void select(VoidCallback action) {
              if (closing || ModalRoute.of(menuContext)?.isCurrent != true) {
                return;
              }
              closing = true;
              Navigator.of(menuContext, rootNavigator: true).pop(action);
            }

            final currentCatalog = catalog;
            if (currentCatalog != null) {
              return NanoBroadcastCatalogMenu(
                catalog: currentCatalog,
                onBack: () => setMenuState(() => catalog = null),
                onPick: (item) =>
                    select(() => widget.onCatalogItem?.call(item)),
              );
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final action in actions)
                    ListTile(
                      minTileHeight: 48,
                      leading: Icon(action.$2, size: 18),
                      title: Text(action.$1),
                      onTap: () => select(action.$3),
                    ),
                  if (widget.onCatalogItem != null) ...[
                    ListTile(
                      leading: const Icon(Icons.folder_open_outlined, size: 18),
                      title: const Text('Biblioteca'),
                      onTap: () => setMenuState(
                        () => catalog = NanoBroadcastCatalog.library,
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.storefront_outlined, size: 18),
                      title: const Text('Tienda'),
                      onTap: () => setMenuState(
                        () => catalog = NanoBroadcastCatalog.store,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _menuOpen = false);
    }
    if (mounted && !widget.busy) selected?.call();
  }

  /// Comparte el menú de adjuntos y adapta la fila al editor que la aloja.
  @override
  Widget build(BuildContext context) {
    final editor = widget.editor;
    final visual = AutomationVisual.of(context);
    final attach = Builder(
      builder: (anchor) => IconButton(
        tooltip: 'Adjuntar',
        onPressed: widget.busy || _menuOpen
            ? null
            : () => _openAttachments(anchor),
        padding: editor == null ? null : EdgeInsets.zero,
        constraints: editor == null
            ? null
            : const BoxConstraints(minWidth: 44, minHeight: 44),
        color: editor == null ? null : visual.textMuted,
        icon: editor == null
            ? const Icon(Icons.add_rounded)
            : const Icon(CupertinoIcons.plus_circle_fill, size: 26),
      ),
    );
    final onSend = widget.canSend && !widget.busy ? widget.onSend : null;
    if (editor != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          attach,
          const SizedBox(width: 4),
          Expanded(child: editor),
          const SizedBox(width: 6),
          NanoBroadcastSendPill(
            canSend: widget.canSend,
            busy: widget.busy,
            onSend: onSend,
            onAudio: widget.onAudio,
          ),
        ],
      );
    }
    return Row(
      children: [
        attach,
        Text('Adjuntar', style: Theme.of(context).textTheme.labelMedium),
        const Spacer(),
        IconButton.filled(
          tooltip: widget.busy ? 'Enviando' : 'Enviar',
          onPressed: onSend,
          icon: widget.busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.arrow_upward_rounded, size: 20),
        ),
      ],
    );
  }
}
