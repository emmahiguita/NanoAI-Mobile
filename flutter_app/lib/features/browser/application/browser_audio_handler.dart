import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'browser_audio_data_parser.dart';
import 'browser_webview_registry.dart';

/// Publica medios reales en Android AudioService y dirige controles al WebView.
///
/// - QUÉ HACE: Conecta MediaSessionCompat/notificación con `<audio>`/`<video>`.
/// - CÓMO: Escucha el handler JS `audioState` y enruta play/pause/seek/next/prev.
/// - POR QUÉ: Permite música en segundo plano/pantalla apagada sin ser silenciado.
class BrowserAudioHandler extends BaseAudioHandler {
  BrowserAudioHandler(ProviderContainer container) {
    final registry = container.read(browserWebViewRegistryProvider);
    registry.onMediaSourceRemoved = detachSource;
    // Protege la pestaña contra pausa/expulsión LRU solo mientras suena o carga
    // búfer; cuando el usuario pausa, libera protección para recuperar RAM de Chromium.
    registry.isTabMediaActive = (tabId) =>
        (_sourceId == tabId || playingTabIdNotifier.value == tabId) &&
        (playbackState.value.playing ||
            playbackState.value.processingState ==
                AudioProcessingState.buffering);
  }

  String? _sourceId;
  InAppWebViewController? _controller;
  int _commandGeneration = 0;
  Timer? _endGraceTimer;

  /// Notifica el ID de la pestaña que tiene sonido activo (para el badge estilo laptop).
  final ValueNotifier<String?> playingTabIdNotifier = ValueNotifier<String?>(null);
  String? get playingTabId => playingTabIdNotifier.value;

  /// Controlador vigente por fuente (pestaña o PiP) para descartar eventos caducados.
  final Map<String, InAppWebViewController> _sources = {};

  /// Registra el canal bidireccional JS -> Flutter y limpia cualquier controlador
  /// anterior de la misma pestaña para evitar handlers zombi en memoria.
  void attachSource(String sourceId, InAppWebViewController controller) {
    final previous = _sources[sourceId];
    if (previous != null && !identical(previous, controller)) {
      previous.removeJavaScriptHandler(handlerName: 'audioState');
    }
    _sources[sourceId] = controller;
    controller.addJavaScriptHandler(
      handlerName: 'audioState',
      callback: (args) {
        if (identical(_sources[sourceId], controller) &&
            args.isNotEmpty &&
            args.first is Map) {
          _update(sourceId, controller, args.first as Map);
        }
        return null;
      },
    );
  }

  /// Actualiza metadatos y controles multimedia solo si la fuente está sonando.
  void _update(String sourceId, InAppWebViewController controller, Map data) {
    final playing = data['playing'] == true;
    final buffering = data['buffering'] == true;
    if (sourceId != _sourceId && !playing) return;
    if (data['present'] != true || data['ended'] == true) {
      if (_sourceId == sourceId && _endGraceTimer == null) {
        _endGraceTimer = Timer(
          Duration(seconds: data['ended'] == true ? 5 : 2),
          () => clearSource(sourceId),
        );
      }
      return;
    }
    _endGraceTimer?.cancel();
    _endGraceTimer = null;
    if (_sourceId != sourceId) ++_commandGeneration;
    _sourceId = sourceId;
    _controller = controller;
    playingTabIdNotifier.value = playing ? sourceId : null;
    final duration = BrowserAudioDataParser.duration(data['duration']);
    final item = BrowserAudioDataParser.toMediaItem(sourceId, data, duration);
    if (mediaItem.value != item) mediaItem.add(item);
    final controls = _buildControls(
      playing: playing,
      prev: data['previous'] == true,
      next: data['next'] == true,
    );
    playbackState.add(
      playbackState.value.copyWith(
        controls: controls,
        androidCompactActionIndices: List.generate(
          controls.length.clamp(1, 3),
          (i) => i,
        ),
        systemActions: {if (duration > Duration.zero) MediaAction.seek},
        playing: playing,
        processingState: buffering
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        updatePosition: BrowserAudioDataParser.duration(data['position']),
        speed: BrowserAudioDataParser.positiveNumber(data['speed'], 1),
      ),
    );
  }

  /// Limpia la sesión y retira la notificación nativa de Android.
  void clearSource(String sourceId) {
    if (_sourceId != sourceId) return;
    _endGraceTimer?.cancel();
    _endGraceTimer = null;
    ++_commandGeneration;
    _sourceId = null;
    _controller = null;
    playingTabIdNotifier.value = null;
    playbackState.add(PlaybackState(processingState: AudioProcessingState.idle));
    mediaItem.add(null);
  }

  /// Desconecta el callback JS y limpia la sesión al destruirse la pestaña.
  void detachSource(String sourceId) {
    _sources
        .remove(sourceId)
        ?.removeJavaScriptHandler(handlerName: 'audioState');
    clearSource(sourceId);
  }

  /// Envía comandos (play, pause, seek, next, prev) al script inyectado en la página.
  Future<void> _command(String action, [double? position]) async {
    final controller = _controller;
    final source = _sourceId;
    final generation = _commandGeneration;
    if (controller == null || source == null) return;
    try {
      if (action == 'play') await controller.resume();
      if (generation != _commandGeneration) return;
      await controller.evaluateJavascript(
        source:
            'window.__nanoMediaBridge?.command(${jsonEncode(action)}, ${jsonEncode(position)});',
      );
    } catch (error) {
      debugPrint('[browser-audio] Acción $action falló: $error');
      if (generation == _commandGeneration) clearSource(source);
    }
  }

  List<MediaControl> _buildControls({
    required bool playing,
    bool? prev,
    bool? next,
  }) => [
    if (prev ?? playbackState.value.controls.contains(MediaControl.skipToPrevious))
      MediaControl.skipToPrevious,
    playing ? MediaControl.pause : MediaControl.play,
    if (next ?? playbackState.value.controls.contains(MediaControl.skipToNext))
      MediaControl.skipToNext,
    MediaControl.stop,
  ];

  @override
  Future<void> play() async {
    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: _buildControls(playing: true),
    ));
    if (_sourceId != null) playingTabIdNotifier.value = _sourceId;
    await _command('play');
  }

  @override
  Future<void> pause() async {
    playbackState.add(playbackState.value.copyWith(
      playing: false,
      controls: _buildControls(playing: false),
    ));
    playingTabIdNotifier.value = null;
    await _command('pause');
  }

  @override
  Future<void> seek(Duration position) =>
      _command('seek', position.inMilliseconds / 1000);
  @override
  Future<void> skipToNext() => _command('next');
  @override
  Future<void> skipToPrevious() => _command('previous');

  @override
  Future<void> stop() async {
    final source = _sourceId;
    await _command('pause');
    if (source != null) clearSource(source);
  }

  @override
  Future<void> onTaskRemoved() => stop();
}
