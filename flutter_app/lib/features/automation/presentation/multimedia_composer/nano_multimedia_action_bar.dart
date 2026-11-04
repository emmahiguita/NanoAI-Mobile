import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_anchored_popover.dart';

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
    try {
      selected = await showNanoAnchoredPopover<VoidCallback>(
        anchorContext: anchor,
        label: 'Adjuntar',
        maxWidth: 280,
        builder: (menuContext) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in actions)
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(action.$2, size: 18),
                  title: Text(action.$1),
                  onTap: () {
                    if (closing ||
                        ModalRoute.of(menuContext)?.isCurrent != true) {
                      return;
                    }
                    closing = true;
                    Navigator.of(
                      menuContext,
                      rootNavigator: true,
                    ).pop(action.$3);
                  },
                ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _menuOpen = false);
    }
    if (mounted && !widget.busy) selected?.call();
  }

  /// Los objetivos tactiles se conservan sin comprimir seis iconos en una fila.
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Builder(
        builder: (anchor) => IconButton(
          tooltip: 'Adjuntar',
          onPressed: widget.busy || _menuOpen
              ? null
              : () => _openAttachments(anchor),
          icon: const Icon(Icons.add_rounded),
        ),
      ),
      Text('Adjuntar', style: Theme.of(context).textTheme.labelMedium),
      const Spacer(),
      IconButton.filled(
        tooltip: widget.busy ? 'Enviando' : 'Enviar',
        onPressed: widget.canSend && !widget.busy ? widget.onSend : null,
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
