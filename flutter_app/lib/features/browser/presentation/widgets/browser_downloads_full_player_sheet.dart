// browser_downloads_full_player_sheet.dart — Reproductor expandido a pantalla completa en hoja.
//
// QUÉ HACE:
// Presenta una vista de reproductor estilo flagship Material 3 Expressive con portada grande
// iluminada, barras de ecualizador animadas, seekbar interactivo, saltos `±10s`, aleatorio,
// repetir, velocidad, temporizador de sueño y cola en vivo.
//
// CÓMO FUNCIONA:
// Se abre al tocar el mini-reproductor de Descargas, escucha
// [BrowserAudioPlaylistController.state] y delega selectores secundarios a
// `browser_downloads_player_modals.dart`.
//
// POR QUÉ EXISTE:
// Ofrece una experiencia de escucha inmersiva y profesional sin duplicar motores (< 199L, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../automation/presentation/messaging_center/messaging_ambient_backdrop.dart';
import '../../application/browser_audio_playlist_controller.dart';
import '../../domain/browser_audio_track.dart';
import 'browser_audio_artwork_view.dart';
import 'browser_audio_equalizer_bars.dart';
import 'browser_downloads_player_modals.dart';

/// Hoja modal del reproductor expandido para las pistas de Descargas y caché offline.
class BrowserDownloadsFullPlayerSheet extends StatefulWidget {
  const BrowserDownloadsFullPlayerSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context, useRootNavigator: true, isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: (_) => const BrowserDownloadsFullPlayerSheet(),
  );

  @override
  State<BrowserDownloadsFullPlayerSheet> createState() => _BrowserDownloadsFullPlayerSheetState();
}

class _BrowserDownloadsFullPlayerSheetState extends State<BrowserDownloadsFullPlayerSheet> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BrowserAudioPlayerState>(
    valueListenable: BrowserAudioPlaylistController.state,
    builder: (context, s, _) {
      final track = s.current;
      if (track == null) return const SizedBox.shrink();
      final cs = Theme.of(context).colorScheme;
      final durationMs = s.duration.inMilliseconds.toDouble();
      final maxMs = durationMs > 0 ? durationMs : 1.0;
      final curMs = (_dragMs ?? s.position.inMilliseconds.toDouble()).clamp(0.0, maxMs);
      final speedLabel = '${s.speed == s.speed.roundToDouble() ? s.speed.toInt() : s.speed}x';

      final isDark = Theme.of(context).brightness == Brightness.dark;
      final nanoColors = NanoThemeExtension.of(context).colors;
      final playFg = ThemeData.estimateBrightnessForColor(cs.primary) == Brightness.dark
          ? Colors.white
          : const Color(0xFF0F172A);

      return ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: isDark ? nanoColors.background : const Color(0xFFF8FAFC)),
            ),
            Positioned.fill(child: MessagingAmbientBackdrop(isDark: isDark)),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(tooltip: 'Minimizar', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28)),
                  Expanded(
                    child: Column(
                      children: [
                        Text('REPRODUCIENDO AHORA', style: TextStyle(fontSize: 10.5, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                        Text(track.isOfflineCache ? 'Caché Offline · 0 datos' : 'Biblioteca Descargas · ${track.formatBadge}', style: TextStyle(fontSize: 11.5, color: cs.primary, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  IconButton(tooltip: 'Detener y cerrar', onPressed: () { BrowserAudioPlaylistController.stop(); Navigator.of(context).pop(); }, icon: const Icon(Icons.stop_circle_outlined, size: 22)),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: s.playing ? 0.30 : 0.14), blurRadius: 28, spreadRadius: 2, offset: const Offset(0, 10))],
                ),
                child: BrowserAudioArtworkView(
                  size: 210,
                  borderRadius: 28,
                  artworkPath: track.artworkPath,
                  videoId: track.videoId,
                  isActive: s.playing,
                  isPlaying: s.playing,
                  fallbackIconSize: 78,
                  cacheWidth: 512,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: cs.onSurface, height: 1.15)),
                        const SizedBox(height: 4),
                        Text(s.error ?? (s.buffering ? 'Cargando pista local…' : (track.artist ?? track.subtitle)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: s.error != null ? cs.error : cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  BrowserAudioEqualizerBars(isPlaying: s.playing, color: cs.primary, size: 20),
                ],
              ),
              const SizedBox(height: 14),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7)),
                child: Slider(
                  value: curMs, min: 0, max: maxMs,
                  onChanged: durationMs > 0 ? (v) => setState(() => _dragMs = v) : null,
                  onChangeEnd: durationMs > 0 ? (v) { setState(() => _dragMs = null); BrowserAudioPlaylistController.seek(Duration(milliseconds: v.round())); } : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Text(BrowserAudioTrack.formatDuration(Duration(milliseconds: curMs.round())), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                    const Spacer(),
                    Text(durationMs > 0 ? BrowserAudioTrack.formatDuration(s.duration) : '--:--', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // FittedBox evita overflow horizontal en pantallas estrechas (320-360 dp) o escala de fuente alta.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(tooltip: 'Aleatorio', onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.toggleShuffle(); }, icon: Icon(Icons.shuffle_rounded, color: s.shuffle ? cs.primary : cs.onSurfaceVariant)),
                    IconButton(tooltip: 'Anterior', onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.previous(); }, icon: const Icon(Icons.skip_previous_rounded, size: 32)),
                    IconButton(tooltip: '-10 s', onPressed: () => BrowserAudioPlaylistController.skipBy(const Duration(seconds: -10)), icon: const Icon(Icons.replay_10_rounded, size: 24)),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        minimumSize: const Size(64, 64),
                        padding: EdgeInsets.zero,
                        backgroundColor: cs.primary,
                        foregroundColor: playFg,
                      ),
                      onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.togglePlayPause(); },
                      child: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 34),
                    ),
                    IconButton(tooltip: '+10 s', onPressed: () => BrowserAudioPlaylistController.skipBy(const Duration(seconds: 10)), icon: const Icon(Icons.forward_10_rounded, size: 24)),
                    IconButton(tooltip: 'Siguiente', onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.next(); }, icon: const Icon(Icons.skip_next_rounded, size: 32)),
                    IconButton(tooltip: 'Repetir', onPressed: () { HapticFeedback.selectionClick(); BrowserAudioPlaylistController.cycleRepeatMode(); }, icon: Icon(s.repeatMode == BrowserRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: s.repeatMode == BrowserRepeatMode.off ? cs.onSurfaceVariant : cs.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  TextButton.icon(onPressed: () => showAudioSpeedSheet(context), icon: const Icon(Icons.speed_rounded, size: 17), label: Text(speedLabel)),
                  TextButton.icon(
                    onPressed: () => showAudioSleepSheet(context),
                    icon: Icon(s.isSleepActive ? Icons.bedtime_rounded : Icons.bedtime_outlined, size: 17, color: s.isSleepActive ? cs.primary : null),
                    label: Text(s.sleepAfterTrack ? 'Fin pista' : (s.sleepTimerEnd != null ? 'Activo' : 'Sueño')),
                  ),
                  TextButton.icon(onPressed: () => showAudioQueueSheet(context), icon: const Icon(Icons.queue_music_rounded, size: 17), label: Text('Cola (${s.queue.length})')),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
          ],
        ),
      );
    },
  );
}
