// browser_downloads_player_modals.dart — Selectores de velocidad, temporizador y cola en vivo.
//
// QUÉ HACE:
// Ofrece hojas modales ligeras para ajustar velocidad de reproducción (`0.75x`–`2.0x`),
// programar el temporizador de sueño (`10/20/30/60 min` o `Fin de pista`) y gestionar la
// cola activa ("A continuación").
//
// CÓMO FUNCIONA:
// Se conecta directamente a [BrowserAudioPlaylistController] sin duplicar estado ni lógica.
//
// POR QUÉ EXISTE:
// Mantiene `browser_downloads_full_player_sheet.dart` por debajo de 195 líneas (SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/browser_audio_playlist_controller.dart';
import 'browser_audio_artwork_view.dart';

/// Hoja selector de velocidad de reproducción (`0.75x` a `2.0x`).
Future<void> showAudioSpeedSheet(BuildContext context) {
  const speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ValueListenableBuilder<BrowserAudioPlayerState>(
      valueListenable: BrowserAudioPlaylistController.state,
      builder: (_, s, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Velocidad de reproducción', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sp in speeds)
                    ChoiceChip(
                      label: Text('${sp == sp.roundToDouble() ? sp.toInt() : sp}x'),
                      selected: (s.speed - sp).abs() < 0.05,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        BrowserAudioPlaylistController.setSpeed(sp);
                        Navigator.of(ctx).pop();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Hoja selector de temporizador de apagado automático.
Future<void> showAudioSleepSheet(BuildContext context) {
  const options = <(String, Duration?, bool)>[
    ('Desactivado', null, false),
    ('10 minutos', Duration(minutes: 10), false),
    ('20 minutos', Duration(minutes: 20), false),
    ('30 minutos', Duration(minutes: 30), false),
    ('60 minutos', Duration(minutes: 60), false),
    ('Al finalizar esta canción', null, true),
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ValueListenableBuilder<BrowserAudioPlayerState>(
      valueListenable: BrowserAudioPlaylistController.state,
      builder: (_, s, _) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Temporizador de sueño', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            for (final (label, dur, endOfTrack) in options)
              ListTile(
                dense: true,
                leading: Icon(
                  dur == null && !endOfTrack ? Icons.timer_off_outlined : Icons.bedtime_outlined,
                  color: (endOfTrack && s.sleepAfterTrack) || (!endOfTrack && dur == null && !s.isSleepActive)
                      ? Theme.of(ctx).colorScheme.primary
                      : null,
                ),
                title: Text(label),
                onTap: () {
                  HapticFeedback.selectionClick();
                  BrowserAudioPlaylistController.setSleepTimer(dur, afterCurrentTrack: endOfTrack);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

/// Hoja con la cola de reproducción activa ("A continuación").
Future<void> showAudioQueueSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.58,
    maxChildSize: 0.85,
    builder: (_, scrollCtrl) => ValueListenableBuilder<BrowserAudioPlayerState>(
      valueListenable: BrowserAudioPlaylistController.state,
      builder: (_, s, _) {
        final cs = Theme.of(ctx).colorScheme;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  const Expanded(child: Text('Cola de reproducción', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  Text('${s.queue.length} pistas', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ReorderableListView.builder(
                scrollController: scrollCtrl,
                buildDefaultDragHandles: false,
                itemCount: s.queue.length,
                onReorderItem: (oldIdx, newIdx) {
                  HapticFeedback.selectionClick();
                  BrowserAudioPlaylistController.reorderQueue(oldIdx, newIdx);
                },
                itemBuilder: (_, i) {
                  final track = s.queue[i];
                  final active = i == s.currentIndex;
                  return ListTile(
                    key: ValueKey('queue_${track.id}'),
                    dense: true,
                    selected: active,
                    leading: BrowserAudioArtworkView(
                      size: 38,
                      borderRadius: 9,
                      artworkPath: track.artworkPath,
                      videoId: track.videoId,
                      isActive: active,
                      isPlaying: active && s.playing,
                      showIndex: i,
                      showEqualizerOverlay: active,
                      cacheWidth: 110,
                    ),
                    title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                    subtitle: Text(track.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ReorderableDragStartListener(
                          index: i,
                          child: Icon(Icons.drag_handle_rounded, size: 19, color: cs.onSurfaceVariant),
                        ),
                        IconButton(
                          tooltip: 'Quitar de cola',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => BrowserAudioPlaylistController.removeTrack(track.id),
                        ),
                      ],
                    ),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      BrowserAudioPlaylistController.jumpToIndex(i);
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  ),
);
