// browser_offline_music_bar.dart — Mini reproductor offline Media3 para la pestaña Música.
//
// QUÉ HACE:
// Muestra la pista activa reproducida 100% sin datos ni Wi-Fi desde [BrowserOfflineMusicCache]
// con controles directos de Pausa/Reanudar y Detener.
//
// CÓMO FUNCIONA:
// Escucha [BrowserOfflineMusicCache.offlineNowPlaying] y delega acciones a Media3 nativo.
//
// POR QUÉ EXISTE:
// Mantiene `browser_youtube_music_history_view.dart` por debajo de 200 líneas (SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/browser_offline_music_cache.dart';

/// Barra compacta que aparece cuando suena una pista del caché local offline (0 bytes de red).
class BrowserOfflineMusicBar extends StatelessWidget {
  const BrowserOfflineMusicBar({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<OfflineTrackState?>(
    valueListenable: BrowserOfflineMusicCache.offlineNowPlaying,
    builder: (context, active, _) {
      if (active == null) return const SizedBox.shrink();
      final cs = Theme.of(context).colorScheme;
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.offline_pin_rounded, size: 18, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    active.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    active.playing ? 'Reproduciendo Offline · 0 datos' : 'Pausado Offline',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Anterior',
              icon: const Icon(Icons.skip_previous_rounded, size: 20),
              onPressed: () {
                HapticFeedback.selectionClick();
                BrowserOfflineMusicCache.playPreviousOffline();
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: active.playing ? 'Pausar' : 'Reanudar',
              icon: Icon(active.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
              onPressed: () {
                HapticFeedback.selectionClick();
                BrowserOfflineMusicCache.togglePause();
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Siguiente',
              icon: const Icon(Icons.skip_next_rounded, size: 20),
              onPressed: () {
                HapticFeedback.selectionClick();
                BrowserOfflineMusicCache.playNextOffline();
              },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Detener',
              icon: const Icon(Icons.stop_rounded, size: 20),
              onPressed: () {
                HapticFeedback.selectionClick();
                BrowserOfflineMusicCache.stopOffline();
              },
            ),
          ],
        ),
      );
    },
  );
}
