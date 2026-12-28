// browser_audio_equalizer_bars.dart — Barras animadas ligeras de ecualizador activo.
//
// QUÉ HACE:
// Renderiza 3 barras verticales sincronizadas que indican visualmente qué pista se está
// reproduciendo en tiempo real dentro de la playlist y el reproductor expandido.
//
// CÓMO FUNCIONA:
// Usa un único [AnimationController] (sin blurs ni capas costosas), se detiene en reposo
// cuando `isPlaying` es `false`, respeta movimiento reducido del sistema y libera el
// controlador en `dispose()`.
//
// POR QUÉ EXISTE:
// Da identidad visual de reproductor profesional sin impactar batería ni memoria (< 85L, SRP).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Indicador animado de 3 barras para la canción actualmente en reproducción.
class BrowserAudioEqualizerBars extends StatefulWidget {
  const BrowserAudioEqualizerBars({
    super.key,
    required this.isPlaying,
    required this.color,
    this.size = 18,
  });

  final bool isPlaying;
  final Color color;
  final double size;

  @override
  State<BrowserAudioEqualizerBars> createState() => _BrowserAudioEqualizerBarsState();
}

class _BrowserAudioEqualizerBarsState extends State<BrowserAudioEqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant BrowserAudioEqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _sync();
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.isPlaying && !reduced) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barW = widget.size * 0.19;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final t = _ctrl.value * 2 * math.pi;
          final heights = widget.isPlaying
              ? [0.42 + 0.52 * (0.5 + 0.5 * math.sin(t)), 0.35 + 0.62 * (0.5 + 0.5 * math.sin(t + 2.1)), 0.38 + 0.52 * (0.5 + 0.5 * math.sin(t + 4.2))]
              : const [0.35, 0.55, 0.30];
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final h in heights)
                Container(
                  width: barW,
                  height: widget.size * h,
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(barW),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
