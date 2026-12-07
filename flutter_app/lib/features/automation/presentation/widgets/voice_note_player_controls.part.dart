// voice_note_player_controls.part.dart — Interfaz Material 3 Expressive de la tarjeta de nota de voz.
//
// QUÉ HACE:
// Renderiza el botón circular accesible de reproducción, el `Slider` interactivo de posición,
// el selector táctil de velocidad (`1x`/`1.5x`/`2x`) y el botón de transcripción IA.
//
// POR QUÉ EXISTE:
// Separa la capa de presentación del estado multimedia de `voice_note_player_card.dart` (< 199 líneas).

part of 'voice_note_player_card.dart';

class _VoiceNoteCardBody extends StatelessWidget {
  const _VoiceNoteCardBody({
    required this.isInbound,
    required this.isPlaying,
    required this.positionMs,
    required this.durationMs,
    required this.speed,
    required this.isTranscribing,
    required this.transcription,
    required this.onTogglePlay,
    required this.onSeekRatio,
    required this.onCycleSpeed,
    required this.onTranscribe,
  });

  final bool isInbound;
  final bool isPlaying;
  final int positionMs;
  final int durationMs;
  final double speed;
  final bool isTranscribing;
  final String? transcription;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSeekRatio;
  final VoidCallback onCycleSpeed;
  final VoidCallback onTranscribe;

  String _formatMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 359999);
    return '${totalSec ~/ 60}:${(totalSec % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final ratio = durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.0;
    final speedLabel = speed == 1.0 ? '1x' : '${speed}x';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      constraints: const BoxConstraints(maxWidth: 324),
      decoration: BoxDecoration(
        color: isInbound
            ? colors.surfaceContainerHigh.withValues(alpha: isDark ? 0.92 : 0.98)
            : colors.primaryContainer.withValues(alpha: isDark ? 0.36 : 0.52),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.55),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: isPlaying ? 'Pausar nota de voz' : 'Reproducir nota de voz',
                child: IconButton.filled(
                  onPressed: onTogglePlay,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                  ),
                  icon: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
                        activeTrackColor: colors.primary,
                        inactiveTrackColor: colors.onSurface.withValues(alpha: 0.16),
                        thumbColor: colors.primary,
                      ),
                      child: Slider(
                        value: ratio,
                        onChanged: onSeekRatio,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatMs(positionMs),
                            style: TextStyle(fontSize: 10.5, color: colors.onSurfaceVariant),
                          ),
                          Text(
                            _formatMs(durationMs),
                            style: TextStyle(fontSize: 10.5, color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Semantics(
                button: true,
                label: 'Velocidad $speedLabel',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onCycleSpeed,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 32),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      speedLabel,
                      style: TextStyle(
                        color: colors.onSecondaryContainer,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: isTranscribing ? null : onTranscribe,
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size.fromHeight(34),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              side: BorderSide(color: colors.outlineVariant),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: Icon(
              isTranscribing ? Icons.sync_rounded : Icons.graphic_eq_rounded,
              size: 15,
            ),
            label: Text(
              isTranscribing
                  ? 'Transcribiendo audio...'
                  : (transcription?.isNotEmpty == true
                        ? 'Re-transcribir nota de voz'
                        : 'Transcribir nota de voz'),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
          if (transcription != null && transcription!.isNotEmpty)
            VoiceNoteTranscriptionBox(text: transcription!),
        ],
      ),
    );
  }
}
