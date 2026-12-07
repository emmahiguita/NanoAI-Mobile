// browser_media_mini_player_controls.part.dart — Subcomponentes accesibles M3 del mini-reproductor.
//
// QUÉ HACE:
// Renderiza la miniatura 16:9 con fallback semántico del tema, la columna de título/estado y los
// botones de transporte multimedia con área táctil >= 40×40 dp conforme a Material 3 Expressive.
//
// POR QUÉ EXISTE:
// Separa la presentación atómica de controles de `browser_media_mini_player.dart` (< 199 líneas, SRP).

part of 'browser_media_mini_player.dart';

class _MiniPlayerTransportRow extends StatelessWidget {
  const _MiniPlayerTransportRow({
    required this.item,
    required this.state,
    required this.isLand,
    required this.hasPrev,
    required this.hasNext,
  });

  final MediaItem item;
  final PlaybackState state;
  final bool isLand;
  final bool hasPrev;
  final bool hasNext;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _ArtworkThumb(artUri: item.artUri, width: isLand ? 50 : 56, height: isLand ? 30 : 34),
          const SizedBox(width: 10),
          Expanded(child: _TrackMetadataColumn(item: item, state: state, isLand: isLand)),
          if (hasPrev)
            _ActionBtn(
              icon: CupertinoIcons.backward_fill,
              tooltip: 'Anterior',
              onPressed: audioHandler.skipToPrevious,
            ),
          _ActionBtn(
            icon: state.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
            tooltip: state.playing ? 'Pausar' : 'Reproducir',
            highlighted: true,
            onPressed: state.playing ? audioHandler.pause : audioHandler.play,
          ),
          if (hasNext)
            _ActionBtn(
              icon: CupertinoIcons.forward_fill,
              tooltip: 'Siguiente',
              onPressed: audioHandler.skipToNext,
            ),
          _ActionBtn(
            icon: CupertinoIcons.xmark,
            tooltip: 'Detener y cerrar',
            onPressed: audioHandler.stop,
          ),
        ],
      );
}

class _TrackMetadataColumn extends StatelessWidget {
  const _TrackMetadataColumn({
    required this.item,
    required this.state,
    required this.isLand,
  });

  final MediaItem item;
  final PlaybackState state;
  final bool isLand;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final artist = item.artist?.trim() ?? '';
    final statusLabel = state.playing ? 'En reproducción' : 'En pausa';
    final subtitle = artist.isNotEmpty ? '$artist · $statusLabel' : statusLabel;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isLand ? 12 : 13,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isLand ? 10.5 : 11,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ArtworkThumb extends StatelessWidget {
  const _ArtworkThumb({
    required this.artUri,
    required this.width,
    required this.height,
  });

  final Uri? artUri;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Icono vectorial ligero sin descargas de red ni decodificación en hilo UI durante PiP/scroll.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Icon(CupertinoIcons.music_note_2, color: colors.onPrimaryContainer, size: 15),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlighted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tooltip,
      child: IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        padding: EdgeInsets.zero,
        style: highlighted
            ? IconButton.styleFrom(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
              )
            : null,
        icon: Icon(
          icon,
          size: highlighted ? 18 : 16.5,
          color: highlighted ? colors.onPrimaryContainer : colors.onSurface,
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
      ),
    );
  }
}
