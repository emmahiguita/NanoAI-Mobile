// voice_note_player_card.dart — Reproductor Material 3 Expressive de notas de voz con audio real.
//
// QUÉ HACE:
// Reproduce notas de voz con pausa/reanudación exacta, barra deslizante interactiva (`seek`),
// velocidad real de hardware (`1.0x`, `1.5x`, `2.0x`), exclusión mutua entre tarjetas y transcripción.
//
// CÓMO FUNCIONA:
// - Sincroniza `positionMs` con `MediaPlayer.currentPosition` vía [VoiceNoteAudioBridge] cada 220 ms
//   solo mientras está reproduciendo, liberando recursos determinísticamente en `dispose()`.
// - Escucha `activePathNotifier` para pausar esta tarjeta si el usuario reproduce otra nota de voz.
//
// POR QUÉ EXISTE:
// Corrige el bug donde la velocidad solo aceleraba un `Timer` falso y reduce el archivo de 301 a < 199 líneas.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/services/nano_runtime_api.dart';
import '../../data/media/voice_note_audio_bridge.dart';
import 'voice_note_transcriber.dart';
import 'voice_note_transcription_box.dart';

part 'voice_note_player_controls.part.dart';

/// Reproductor interactivo de notas de voz con sincronización nativa real y transcripción IA.
class VoiceNotePlayerCard extends StatefulWidget {
  final String audioPathOrUrl;
  final bool isInbound;

  const VoiceNotePlayerCard({
    super.key,
    required this.audioPathOrUrl,
    this.isInbound = true,
  });

  @override
  State<VoiceNotePlayerCard> createState() => _VoiceNotePlayerCardState();
}

class _VoiceNotePlayerCardState extends State<VoiceNotePlayerCard> {
  final VoiceNoteAudioBridge _bridge = VoiceNoteAudioBridge.instance;
  bool _isPlaying = false;
  double _speed = 1.0;
  int _positionMs = 0;
  int _durationMs = 10000;
  Timer? _pollTimer;
  bool _isTranscribing = false;
  String? _transcription;

  @override
  void initState() {
    super.initState();
    _transcription = VoiceNoteTranscriber.getCached(widget.audioPathOrUrl);
    _bridge.activePathNotifier.addListener(_onActivePathChanged);
    unawaited(_initRealDuration());
  }

  @override
  void didUpdateWidget(covariant VoiceNotePlayerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioPathOrUrl != widget.audioPathOrUrl) {
      _pollTimer?.cancel();
      unawaited(_bridge.stopIfOwner(oldWidget.audioPathOrUrl));
      _isPlaying = false;
      _positionMs = 0;
      _durationMs = 10000;
      _isTranscribing = false;
      _transcription = VoiceNoteTranscriber.getCached(widget.audioPathOrUrl);
      unawaited(_initRealDuration());
    }
  }

  Future<void> _initRealDuration() async {
    final ms = await NanoRuntimeApi.instance.getAudioDuration(widget.audioPathOrUrl);
    if (mounted && ms > 0) {
      setState(() => _durationMs = ms.clamp(500, 3600000));
    }
  }

  void _onActivePathChanged() {
    if (!mounted) return;
    if (_bridge.activePathNotifier.value != widget.audioPathOrUrl && _isPlaying) {
      _pollTimer?.cancel();
      setState(() => _isPlaying = false);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _bridge.activePathNotifier.removeListener(_onActivePathChanged);
    unawaited(_bridge.stopIfOwner(widget.audioPathOrUrl));
    super.dispose();
  }

  Future<void> _togglePlay() async {
    HapticFeedback.selectionClick();
    if (_isPlaying) {
      _pollTimer?.cancel();
      await _bridge.pause();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }
    final resumeFrom = _positionMs >= _durationMs - 150 ? 0 : _positionMs;
    final ok = await _bridge.play(
      widget.audioPathOrUrl,
      speed: _speed,
      positionMs: resumeFrom,
    );
    if (!mounted || !ok) return;
    setState(() {
      _isPlaying = true;
      _positionMs = resumeFrom;
    });
    _startPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 220), (timer) async {
      if (!mounted || _bridge.activePathNotifier.value != widget.audioPathOrUrl) {
        timer.cancel();
        return;
      }
      final status = await _bridge.getStatus();
      if (!mounted) return;
      if (status.durationMs > 0) _durationMs = status.durationMs;
      if (!status.playing) {
        timer.cancel();
        final ended = status.positionMs >= _durationMs - 220 || status.positionMs == 0;
        setState(() {
          _isPlaying = false;
          if (ended) _positionMs = 0;
        });
        return;
      }
      setState(() => _positionMs = status.positionMs.clamp(0, _durationMs));
    });
  }

  Future<void> _onSeekChanged(double ratio) async {
    final targetMs = (ratio.clamp(0.0, 1.0) * _durationMs).round();
    setState(() => _positionMs = targetMs);
    if (_bridge.activePathNotifier.value == widget.audioPathOrUrl) {
      await _bridge.seek(targetMs);
    }
  }

  Future<void> _cycleSpeed() async {
    HapticFeedback.selectionClick();
    final next = _speed == 1.0 ? 1.5 : (_speed == 1.5 ? 2.0 : 1.0);
    setState(() => _speed = next);
    if (_bridge.activePathNotifier.value == widget.audioPathOrUrl) {
      await _bridge.setSpeed(next);
    }
  }

  Future<void> _startTranscribing() async {
    if (_isTranscribing) return;
    setState(() {
      _isTranscribing = true;
      _transcription = '';
    });
    final result = await VoiceNoteTranscriber.transcribe(
      audioPathOrUrl: widget.audioPathOrUrl,
      force: true,
      onPartialText: (partial) {
        if (mounted) setState(() => _transcription = partial);
      },
    );
    if (mounted) {
      setState(() {
        _transcription = result;
        _isTranscribing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _VoiceNoteCardBody(
        isInbound: widget.isInbound,
        isPlaying: _isPlaying,
        positionMs: _positionMs,
        durationMs: _durationMs,
        speed: _speed,
        isTranscribing: _isTranscribing,
        transcription: _transcription,
        onTogglePlay: _togglePlay,
        onSeekRatio: _onSeekChanged,
        onCycleSpeed: _cycleSpeed,
        onTranscribe: _startTranscribing,
      );
}
