// browser_downloads_playlist_tile.dart — Fila profesional de pista MP3/offline en Descargas.
//
// QUÉ HACE:
// Muestra cada canción con portada local o índice, ecualizador animado cuando suena, duración
// real (`3:42` desde `MediaStore`), badge de formato/origen, deslizamiento para eliminar y menú
// contextual (`Reproducir siguiente`, `Compartir`, `Copiar enlace`, `Eliminar`).
//
// CÓMO FUNCIONA:
// Envuelve la tarjeta en [Dismissible] (`endToStart`) y delega portada y menú a
// `browser_downloads_playlist_art.part.dart`.
//
// POR QUÉ EXISTE:
// Separa la presentación de filas musicales de `browser_downloads_sheet.dart` (< 170L, SRP).
library;

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/browser_audio_track.dart';
import 'browser_audio_artwork_view.dart';

part 'browser_downloads_playlist_art.part.dart';

/// Tarjeta individual de una pista reproducible dentro de la playlist de Descargas.
class BrowserDownloadsPlaylistTile extends StatelessWidget {
  const BrowserDownloadsPlaylistTile({
    super.key,
    required this.track,
    required this.index,
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
    required this.onShare,
    required this.onDelete,
    this.onQueueNext,
    this.onCopySource,
  });

  final BrowserAudioTrack track;
  final int index;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onShare;
  final VoidCallback? onQueueNext;
  final VoidCallback onDelete;
  final VoidCallback? onCopySource;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final offlineFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534);
    final isDesktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    final durLabel = track.formattedDuration;

    return Dismissible(
      key: ValueKey('dl_track_${track.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Quitar pista?'),
          content: Text('Se quitará «${track.title}» de Descargas y la cola.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitar')),
          ],
        ),
      ),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        decoration: BoxDecoration(
          color: cs.errorContainer.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(CupertinoIcons.delete, color: cs.error, size: 20),
      ),
      onDismissed: (_) => onDelete(),
      child: Material(
        color: isActive ? cs.primaryContainer.withValues(alpha: 0.44) : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isActive ? cs.primary.withValues(alpha: 0.55) : cs.outlineVariant.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                BrowserAudioArtworkView(
                  size: 46,
                  borderRadius: 11,
                  artworkPath: track.artworkPath,
                  videoId: track.videoId,
                  isActive: isActive,
                  isPlaying: isPlaying,
                  showIndex: index,
                  showEqualizerOverlay: true,
                  cacheWidth: 140,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isActive ? cs.primary : cs.onSurface,
                          fontSize: 13.5,
                          fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: track.isOfflineCache
                                  ? const Color(0xFF16A34A).withValues(alpha: 0.16)
                                  : cs.secondaryContainer,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              track.formatBadge,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: track.isOfflineCache ? offlineFg : cs.onSecondaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              track.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (durLabel != null) ...[
                  Text(durLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
                  const SizedBox(width: 4),
                ],
                IconButton(
                  tooltip: isActive && isPlaying ? 'Pausar' : 'Reproducir',
                  visualDensity: VisualDensity.compact,
                  onPressed: onTap,
                  icon: Icon(
                    isActive && isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                    size: 27,
                    color: isActive ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
                _PlaylistOverflowMenu(
                  isDesktop: isDesktop,
                  onQueueNext: onQueueNext,
                  onShare: onShare,
                  onCopySource: onCopySource,
                  onDelete: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
