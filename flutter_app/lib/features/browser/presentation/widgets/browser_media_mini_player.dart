// browser_media_mini_player.dart — Orquestador reactivo del mini-reproductor flotante in-app.
//
// QUÉ HACE:
// Escucha `audioHandler.mediaItem` y `audioHandler.playbackState` para presentar la cápsula
// multimedia dentro del navegador y ocultarla con teclado abierto o en la pestaña origen.
//
// POR QUÉ EXISTE:
// Mantiene controles audibles (Anterior, Play/Pausa, Siguiente, Cerrar) al navegar en otra pestaña (< 199 líneas).
library;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/main.dart';

part 'browser_media_mini_player_capsule.part.dart';
part 'browser_media_mini_player_controls.part.dart';

class BrowserMediaMiniPlayer extends StatelessWidget {
  const BrowserMediaMiniPlayer({
    super.key,
    required this.activeTabId,
    required this.onFocusTab,
  });

  final String activeTabId;
  final ValueChanged<String> onFocusTab;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (MediaQuery.viewInsetsOf(context).bottom > 0 ||
        size.height < 340 ||
        size.width < 320) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      initialData: audioHandler.mediaItem.value,
      builder: (context, itemSnap) {
        final item = itemSnap.data;
        final sourceId = audioHandler.activeSourceId;
        if (item == null || sourceId == null || sourceId == activeTabId) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          initialData: audioHandler.playbackState.value,
          builder: (context, stateSnap) {
            final state = stateSnap.data ?? PlaybackState();
            // Solo aparece mientras reproduce activamente en otra pestaña; si está en pausa o idle no estorba.
            if (!state.playing || state.processingState == AudioProcessingState.idle) {
              return const SizedBox.shrink();
            }
            return _MiniPlayerCapsule(
              item: item,
              state: state,
              sourceId: sourceId,
              onFocusTab: onFocusTab,
            );
          },
        );
      },
    );
  }
}
