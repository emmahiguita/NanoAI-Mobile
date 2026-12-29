// browser_music_history_tile.dart — Fila interactiva del historial musical (offline, arrastrable y eliminable).
//
// QUÉ HACE:
// Renderiza cada pista de la pestaña "Música" con miniatura offline/online, badge `Offline listo`,
// botón directo para quitar la canción (`×`), soporte de deslizamiento ([Dismissible]) y asa
// de arrastre ([ReorderableDragStartListener]) para subir/bajar canciones en la cola.
//
// CÓMO FUNCIONA:
// Prioriza la miniatura local (`Image.file`) para funcionar en Modo Avión sin errores de red
// y delega reproducción, borrado y reordenamiento a callbacks del padre.
//
// POR QUÉ EXISTE:
// Mantiene `browser_youtube_music_history_view.dart` limpio y debajo de 160 líneas (SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/browser_music_history_store.dart';
import '../../application/browser_offline_music_cache.dart';

/// Fila de canción con miniatura offline, botón eliminar y manija para reordenar.
class BrowserMusicHistoryTile extends StatelessWidget {
  const BrowserMusicHistoryTile({
    super.key,
    required this.index,
    required this.track,
    required this.isOffline,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final BrowserMusicHistoryEntry track;
  final bool isOffline;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final offlineColor = isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534);
    final localThumb = BrowserOfflineMusicCache.cachedThumbFileSync(track.videoId);
    final fallbackThumb = Container(
      width: 64,
      height: 36,
      color: cs.surfaceContainerHighest,
      child: const Icon(Icons.music_note_rounded, size: 18),
    );

    return Dismissible(
      key: ValueKey('dismiss_${track.videoId}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: cs.errorContainer.withValues(alpha: 0.6),
        child: Icon(Icons.delete_outline_rounded, color: cs.error),
      ),
      onDismissed: (_) => onRemove(),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(Icons.drag_handle_rounded, size: 18, color: cs.onSurfaceVariant),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: localThumb != null
                  ? Image.file(
                      localThumb,
                      width: 64,
                      height: 36,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                      errorBuilder: (_, _, _) => fallbackThumb,
                    )
                  : Image.network(
                      track.thumbnailUrl,
                      width: 64,
                      height: 36,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                      errorBuilder: (_, _, _) => fallbackThumb,
                    ),
            ),
          ],
        ),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          isOffline
              ? 'Offline listo · ${track.artist.isNotEmpty ? track.artist : "0 datos"}'
              : (track.artist.isNotEmpty ? track.artist : 'Solo-Audio · YouTube'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: isOffline ? offlineColor : cs.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isOffline ? Icons.offline_pin_rounded : Icons.play_arrow_rounded,
              size: 18,
              color: isOffline ? offlineColor : cs.primary,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              tooltip: 'Quitar canción',
              icon: Icon(Icons.close_rounded, size: 17, color: cs.onSurfaceVariant),
              onPressed: () {
                HapticFeedback.lightImpact();
                onRemove();
              },
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
