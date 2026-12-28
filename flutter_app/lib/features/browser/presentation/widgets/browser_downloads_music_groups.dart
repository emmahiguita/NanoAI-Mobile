// browser_downloads_music_groups.dart
//
// QUÉ HACE:
// Agrupa y presenta la biblioteca musical como un reproductor profesional por
// Géneros (Beats / Instrumentales, Rap, Urbano, etc.), Artistas o Carpetas locales.
//
// CÓMO FUNCIONA:
// Construye grupos ordenados por cantidad de pistas, muestra tarjetas limpias con
// conteo, tamaño y botón ▶ para reproducir el grupo entero, y permite entrar a ver
// solo las pistas de ese grupo.
//
// POR QUÉ EXISTE:
// Organiza grandes bibliotecas de MP3, instrumentales y beats sin saturar
// `browser_downloads_playlist_section.dart` (< 130 líneas, SRP).

library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/browser_audio_playlist_controller.dart';
import '../../domain/browser_audio_genre_classifier.dart';
import '../../domain/browser_audio_track.dart';

enum BrowserMusicCategoryView { songs, genres, artists, folders }

class BrowserDownloadsMusicGroups extends StatelessWidget {
  const BrowserDownloadsMusicGroups({
    super.key,
    required this.tracks,
    required this.mode,
    required this.onOpenGroup,
  });

  final List<BrowserAudioTrack> tracks;
  final BrowserMusicCategoryView mode;
  final ValueChanged<String> onOpenGroup;

  String _groupKey(BrowserAudioTrack t) => switch (mode) {
    BrowserMusicCategoryView.genres => t.genre,
    BrowserMusicCategoryView.artists =>
      (t.artist ?? '').trim().isNotEmpty ? t.artist!.trim() : 'Artista desconocido',
    BrowserMusicCategoryView.folders => t.folder,
    BrowserMusicCategoryView.songs => 'Todas',
  };

  IconData _iconFor(String key) {
    if (mode == BrowserMusicCategoryView.artists) return Icons.person_outline_rounded;
    if (mode == BrowserMusicCategoryView.folders) return Icons.folder_outlined;
    return switch (key) {
      BrowserAudioGenreClassifier.beats => Icons.graphic_eq_rounded,
      BrowserAudioGenreClassifier.rap => Icons.mic_none_rounded,
      BrowserAudioGenreClassifier.urban => Icons.music_note_rounded,
      BrowserAudioGenreClassifier.electronic => Icons.equalizer_rounded,
      BrowserAudioGenreClassifier.latin => Icons.album_outlined,
      BrowserAudioGenreClassifier.chill => Icons.spa_outlined,
      _ => Icons.library_music_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final grouped = <String, List<BrowserAudioTrack>>{};
    for (final t in tracks) {
      grouped.putIfAbsent(_groupKey(t), () => []).add(t);
    }
    final entries = grouped.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final name = entries[i].key;
        final list = entries[i].value;
        final bytes = list.fold<int>(0, (s, t) => s + t.sizeBytes);
        return Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              HapticFeedback.selectionClick();
              onOpenGroup(name);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(_iconFor(name), color: cs.primary, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${list.length} ${list.length == 1 ? "pista" : "pistas"} · ${BrowserAudioTrack.formatBytes(bytes)}',
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Reproducir $name',
                    icon: Icon(Icons.play_circle_fill_rounded, color: cs.primary, size: 28),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      BrowserAudioPlaylistController.playQueue(list, 0);
                    },
                  ),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant, size: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Estado vacío compartido para las pestañas Música y Archivos de Descargas.
class BrowserDownloadsEmptyView extends StatelessWidget {
  const BrowserDownloadsEmptyView({
    super.key,
    required this.query,
    required this.isMusic,
  });

  final String query;
  final bool isMusic;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isMusic ? Icons.library_music_outlined : Icons.download_for_offline_outlined,
              color: cs.outlineVariant,
              size: 42,
            ),
            const SizedBox(height: 10),
            Text(
              query.isEmpty
                  ? (isMusic ? 'Aún no hay canciones aquí' : 'Aún no hay archivos descargados')
                  : 'Sin resultados para "$query"',
              style: TextStyle(color: cs.onSurface, fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(
              query.isEmpty
                  ? (isMusic
                      ? 'Tus MP3 del teléfono, beats, instrumentales y pistas descargadas u offline aparecerán aquí.'
                      : 'Los documentos, PDFs, APKs y archivos descargados desde el navegador aparecerán aquí.')
                  : 'Prueba otra palabra o cambia de categoría.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
