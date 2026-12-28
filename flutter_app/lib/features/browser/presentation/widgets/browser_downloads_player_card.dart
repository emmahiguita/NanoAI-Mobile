// browser_downloads_player_card.dart — Mini-reproductor expandible anclado al pie de Descargas.
//
// QUÉ HACE:
// Muestra una barra compacta con línea de progreso real en el borde superior, portada local,
// título, indicador de estado/velocidad/sueño y controles `Prev / Play-Pause / Next`. Al tocar
// la barra se abre [BrowserDownloadsFullPlayerSheet] con controles completos.
//
// CÓMO FUNCIONA:
// Escucha [BrowserAudioPlaylistController.state] y calcula el progreso normalizado (`0..1`) sin
// timers ni listeners adicionales.
//
// POR QUÉ EXISTE:
// Permite ver más canciones mientras navegas Descargas y expandir el reproductor con un toque (< 150L).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/browser_audio_playlist_controller.dart';
import 'browser_audio_artwork_view.dart';
import 'browser_downloads_full_player_sheet.dart';

/// Mini-reproductor dockeado dentro de `BrowserDownloadsSheet` (tap para expandir).
class BrowserDownloadsPlayerCard extends StatelessWidget {
  const BrowserDownloadsPlayerCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BrowserAudioPlayerState>(
    valueListenable: BrowserAudioPlaylistController.state,
    builder: (context, s, _) {
      final track = s.current;
      if (track == null) return const SizedBox.shrink();
      final cs = Theme.of(context).colorScheme;
      final durMs = s.duration.inMilliseconds;
      final progress = durMs > 0 ? (s.position.inMilliseconds / durMs).clamp(0.0, 1.0) : 0.0;
      final extras = <String>[
        track.formatBadge,
        track.isOfflineCache ? 'Offline' : 'Descargada',
        if (s.speed != 1.0) '${s.speed}x',
        if (s.isSleepActive) '🌙',
      ].join(' · ');

      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Material(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              BrowserDownloadsFullPlayerSheet.show(context);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                  value: s.buffering ? null : progress,
                  minHeight: 2.5,
                  backgroundColor: cs.outlineVariant.withValues(alpha: 0.25),
                  color: cs.primary,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                  child: Row(
                    children: [
                      BrowserAudioArtworkView(
                        size: 44,
                        borderRadius: 10,
                        artworkPath: track.artworkPath,
                        videoId: track.videoId,
                        isActive: s.playing,
                        isPlaying: s.playing,
                        showEqualizerOverlay: s.playing,
                        cacheWidth: 140,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: cs.onSurface, fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              s.error ?? (s.buffering ? 'Cargando pista…' : extras),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: s.error != null ? cs.error : cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Anterior',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          BrowserAudioPlaylistController.previous();
                        },
                        icon: const Icon(Icons.skip_previous_rounded, size: 22),
                      ),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(38, 38),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          BrowserAudioPlaylistController.togglePlayPause();
                        },
                        child: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 22),
                      ),
                      IconButton(
                        tooltip: 'Siguiente',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          BrowserAudioPlaylistController.next();
                        },
                        icon: const Icon(Icons.skip_next_rounded, size: 22),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
