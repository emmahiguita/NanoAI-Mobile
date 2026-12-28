// browser_audio_artwork_view.dart — Widget unificado de portada real (embebida, offline o YouTube).
//
// QUÉ HACE:
// Resuelve y dibuja la miniatura real de cualquier pista en toda la UI de Descargas con
// prioridad estricta:
// 1. Carátula embebida extraída del archivo (`artworkPath`, JPEG local).
// 2. Miniatura offline en caché de YouTube (`nano_music_cache/<videoId>.jpg`, 0 datos).
// 3. Miniatura de red de YouTube (`mqdefault.jpg`) si hay conexión.
// 4. Placeholder tonal limpio (icono o índice) si no hay portada disponible.
//
// CÓMO FUNCIONA:
// Usa `Image.file` / `Image.network` con `cacheWidth` acotado para no consumir memoria extra
// y superpone opcionalmente [BrowserAudioEqualizerBars] cuando la pista está activa.
//
// POR QUÉ EXISTE:
// Elimina código duplicado entre playlist, mini-player, full-player y pestaña Todos (< 115L, SRP).
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../application/browser_offline_music_cache.dart';
import 'browser_audio_equalizer_bars.dart';

/// Portada real unificada para pistas MP3/M4A descargadas, `MediaStore` y caché offline.
class BrowserAudioArtworkView extends StatelessWidget {
  const BrowserAudioArtworkView({
    super.key,
    required this.size,
    required this.borderRadius,
    this.artworkPath,
    this.videoId,
    this.isActive = false,
    this.isPlaying = false,
    this.showIndex,
    this.fallbackIconSize = 20,
    this.showEqualizerOverlay = false,
    this.cacheWidth = 160,
  });

  final double size;
  final double borderRadius;
  final String? artworkPath;
  final String? videoId;
  final bool isActive;
  final bool isPlaying;
  final int? showIndex;
  final double fallbackIconSize;
  final bool showEqualizerOverlay;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(borderRadius);
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isActive
              ? [cs.primaryContainer, Color.alphaBlend(cs.primary.withValues(alpha: 0.24), cs.surfaceContainerHighest)]
              : [cs.surfaceContainerHighest, cs.surfaceContainerHigh],
        ),
        borderRadius: radius,
      ),
      alignment: Alignment.center,
      child: isActive && showEqualizerOverlay
          ? BrowserAudioEqualizerBars(isPlaying: isPlaying, color: cs.primary, size: (size * 0.38).clamp(14, 24))
          : (showIndex != null
              ? Text('${showIndex! + 1}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant))
              : Icon(isPlaying ? Icons.graphic_eq_rounded : Icons.music_note_rounded, size: fallbackIconSize, color: cs.primary)),
    );

    final localFile = _resolveLocalFile();
    Widget? art;
    if (localFile != null) {
      art = Image.file(localFile, width: size, height: size, fit: BoxFit.cover, cacheWidth: cacheWidth, errorBuilder: (_, _, _) => placeholder);
    } else if (videoId != null && videoId!.isNotEmpty) {
      art = Image.network(
        'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    if (art == null) return placeholder;
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        alignment: Alignment.center,
        children: [
          art,
          if (isActive && showEqualizerOverlay)
            Container(
              width: size,
              height: size,
              color: Colors.black.withValues(alpha: 0.45),
              alignment: Alignment.center,
              child: BrowserAudioEqualizerBars(isPlaying: isPlaying, color: Colors.white, size: (size * 0.36).clamp(14, 22)),
            ),
        ],
      ),
    );
  }

  File? _resolveLocalFile() {
    if (artworkPath != null && artworkPath!.isNotEmpty) {
      final f = File(artworkPath!);
      if (f.existsSync()) return f;
    }
    if (videoId != null && videoId!.isNotEmpty) {
      return BrowserOfflineMusicCache.cachedThumbFileSync(videoId!);
    }
    return null;
  }
}
