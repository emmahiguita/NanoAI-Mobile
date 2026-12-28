part of 'browser_downloads_playlist_tile.dart';

// browser_downloads_playlist_art.part.dart — Menú contextual de acciones de cada pista.
//
// QUÉ HACE:
// Renderiza el menú de opciones (`Reproducir siguiente`, `Compartir`, `Copiar enlace`, `Eliminar`)
// para cada fila de la playlist en Descargas.
//
// CÓMO FUNCIONA:
// Usa `PopupMenuButton` estándar Material 3 delegando cada acción a callbacks del padre.
//
// POR QUÉ EXISTE:
// Mantiene `browser_downloads_playlist_tile.dart` limpio y por debajo de 170 líneas (SRP).

class _PlaylistOverflowMenu extends StatelessWidget {
  const _PlaylistOverflowMenu({
    required this.isDesktop,
    required this.onQueueNext,
    required this.onShare,
    required this.onCopySource,
    required this.onDelete,
  });

  final bool isDesktop;
  final VoidCallback? onQueueNext;
  final VoidCallback? onShare;
  final VoidCallback? onCopySource;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Opciones de canción',
      icon: Icon(Icons.more_vert_rounded, size: 19, color: cs.onSurfaceVariant),
      padding: EdgeInsets.zero,
      onSelected: (value) {
        if (value == 'next') onQueueNext?.call();
        if (value == 'share') onShare?.call();
        if (value == 'copy') onCopySource?.call();
        if (value == 'delete') onDelete();
      },
      itemBuilder: (_) => [
        if (onQueueNext != null)
          const PopupMenuItem(
            value: 'next',
            child: Row(
              children: [
                Icon(Icons.playlist_play_rounded, size: 18),
                SizedBox(width: 8),
                Text('Reproducir siguiente'),
              ],
            ),
          ),
        if (onShare != null)
          PopupMenuItem(
            value: 'share',
            child: Row(
              children: [
                Icon(isDesktop ? CupertinoIcons.folder_open : CupertinoIcons.share, size: 16),
                const SizedBox(width: 8),
                Text(isDesktop ? 'Mostrar carpeta' : 'Compartir'),
              ],
            ),
          ),
        if (onCopySource != null)
          const PopupMenuItem(
            value: 'copy',
            child: Row(
              children: [
                Icon(CupertinoIcons.doc_on_doc, size: 16),
                SizedBox(width: 8),
                Text('Copiar enlace'),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(CupertinoIcons.delete, size: 16, color: cs.error),
              const SizedBox(width: 8),
              Text('Eliminar', style: TextStyle(color: cs.error)),
            ],
          ),
        ),
      ],
    );
  }
}
