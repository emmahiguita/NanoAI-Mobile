import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'browser_webview_registry.dart';

/// Publica medios reales en Android AudioService y dirige los controles al WebView.
///
/// - QUÉ HACE: Conecta la sesión nativa de Android (MediaSessionCompat / notificación)
///   con las etiquetas `<audio>` y `<video>` del Chromium WebView.
/// - CÓMO FUNCIONA: Escucha el handler JavaScript `audioState` inyectado en la página,
///   publica metadatos y estado de reproducción, y responde a los botones de play/pause.
///   Notifica qué pestaña tiene sonido activo (`playingTabIdNotifier`) para mostrar el icono.
/// - POR QUÉ: Permite escuchar YouTube, YouTube Music y podcasts con la app minimizada
///   o la pantalla apagada, sin ser silenciado por el sistema operativo.
class BrowserAudioHandler extends BaseAudioHandler {
  BrowserAudioHandler(ProviderContainer container) {
    final registry = container.read(browserWebViewRegistryProvider);
    registry.onMediaSourceRemoved = detachSource;
    registry.isTabMediaActive = (tabId) =>
        (_sourceId == tabId || playingTabIdNotifier.value == tabId) &&
        (playbackState.value.playing ||
            playbackState.value.processingState == AudioProcessingState.buffering ||
            playbackState.value.processingState == AudioProcessingState.ready);
  }

  String? _sourceId;
  InAppWebViewController? _controller;
  int _commandGeneration = 0;

  /// Notifica el ID de la pestaña que tiene sonido activo (para el badge estilo laptop).
  final ValueNotifier<String?> playingTabIdNotifier = ValueNotifier<String?>(null);
  String? get playingTabId => playingTabIdNotifier.value;

  /// Controlador vigente por fuente (pestaña o PiP) para descartar eventos caducados.
  final Map<String, InAppWebViewController> _sources = {};

  /// Registra el canal bidireccional JS -> Flutter para monitorear el estado multimedia.
  void attachSource(String sourceId, InAppWebViewController controller) {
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
    if (sourceId != _sourceId && !playing) return;
    if (data['present'] != true || data['ended'] == true) {
      clearSource(sourceId);
      return;
    }
    if (_sourceId != sourceId) ++_commandGeneration;
    _sourceId = sourceId;
    _controller = controller;
    playingTabIdNotifier.value = playing ? sourceId : null;
    final duration = _duration(data['duration']);
    final title = data['title']?.toString().trim() ?? '';
    final item = MediaItem(
      id: '$sourceId:${data['mediaId'] ?? ''}',
      title: title.isEmpty ? 'Audio del navegador' : title,
      artist: data['artist']?.toString(),
      duration: duration > Duration.zero ? duration : null,
      artUri: _artwork(data['artwork']),
    );
    if (mediaItem.value != item) mediaItem.add(item);
    final controls = [
      if (data['previous'] == true) MediaControl.skipToPrevious,
      playing ? MediaControl.pause : MediaControl.play,
      if (data['next'] == true) MediaControl.skipToNext,
      MediaControl.stop,
    ];
    playbackState.add(
      playbackState.value.copyWith(
        controls: controls,
        androidCompactActionIndices: List.generate(
          controls.length.clamp(1, 3),
          (i) => i,
        ),
        systemActions: {if (duration > Duration.zero) MediaAction.seek},
        playing: playing,
        processingState: data['buffering'] == true && playing
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        updatePosition: _duration(data['position']),
        speed: _positiveNumber(data['speed'], 1),
      ),
    );
  }

  /// Limpia la sesión y retira la notificación nativa de Android.
  void clearSource(String sourceId) {
    if (_sourceId != sourceId) return;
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

  @override
  Future<void> play() async {
    await _command('play');
    if (_sourceId != null) playingTabIdNotifier.value = _sourceId;
  }

  @override
  Future<void> pause() async {
    await _command('pause');
    playingTabIdNotifier.value = null;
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

  static double _positiveNumber(Object? value, double fallback) =>
      value is num && value.isFinite && value >= 0
          ? value.toDouble()
          : fallback;
  static Duration _duration(Object? value) => Duration(
    milliseconds: (_positiveNumber(value, 0).clamp(0, 31536000) * 1000).round(),
  );
  static Uri? _artwork(Object? value) {
    final uri = Uri.tryParse(value?.toString() ?? '');
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri
        : null;
  }
}
