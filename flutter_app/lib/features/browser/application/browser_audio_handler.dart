// browser_audio_handler.dart — Puente MediaSession nativo y ForegroundService para WebView.
//
// QUÉ HACE:
// Publica medios reales del navegador en Android AudioService y protege la pestaña activa
// contra congelación LRU o estrangulamiento de temporizadores en segundo plano / pantalla apagada.
//
// CÓMO FUNCIONA:
// - Cuando una canción termina (`ended: true`), arma un temporizador Dart de ForegroundService (`1600 ms`)
//   que invoca `autoAdvanceIfEnded()` aun si Chromium difiere sus `setTimeout` en segundo plano.
// - Delega los comandos de transporte salientes a `browser_audio_handler_commands.part.dart`.
//
// POR QUÉ EXISTE:
// Garantiza continuidad musical sin lag en segundo plano y pantalla bloqueada (< 199 líneas).
library;

import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'browser_audio_data_parser.dart';
import 'browser_music_history_store.dart';
import 'browser_offline_music_cache.dart';
import 'browser_webview_registry.dart';

part 'browser_audio_handler_commands.part.dart';
part 'browser_audio_audible.part.dart';

/// Handler de `audio_service` conectado al WebView multimedia activo de Nano Browser.
class BrowserAudioHandler extends BaseAudioHandler with _BrowserAudioCommandsMixin {
  BrowserAudioHandler(ProviderContainer container) {
    _registry = container.read(browserWebViewRegistryProvider);
    _registry.onMediaSourceRemoved = detachSource;
    _registry.isTabMediaActive = (tabId) =>
        isTabAudible(tabId) ||
        ((_sourceId == tabId || playingTabIdNotifier.value == tabId) &&
            (playbackState.value.playing ||
                playbackState.value.processingState ==
                    AudioProcessingState.buffering ||
                _endGraceTimer != null));
  }

  @override
  late final BrowserWebViewRegistry _registry;
  @override
  String? _sourceId;
  String? get activeSourceId => _sourceId;
  @override
  InAppWebViewController? _controller;
  InAppWebViewController? get activeController => _controller;

  @override
  int _commandGeneration = 0;
  Timer? _endGraceTimer;
  Timer? _autoAdvanceTimer;
  Timer? _mediaItemTimer;
  MediaItem? _pendingMediaItem;
  @override
  final ValueNotifier<String?> playingTabIdNotifier = ValueNotifier<String?>(null);
  String? get playingTabId => playingTabIdNotifier.value;

  /// Rastreador de audio por pestaña: mantiene el icono y protege la reproducción
  /// cuando el foco multimedia cambia entre pestañas.
  final _audible = BrowserAudioAudibleTracker();
  ValueNotifier<int> get audibleRevision => _audible.revision;
  bool isTabAudible(String tabId) => _audible.isAudible(tabId);
  final Map<String, InAppWebViewController> _sources = {};

  @override
  void _cancelTimers() {
    _endGraceTimer?.cancel();
    _endGraceTimer = null;
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    _mediaItemTimer?.cancel();
    _mediaItemTimer = null;
    _pendingMediaItem = null;
  }

  /// Enlaza el evento nativo `ACTION_AUDIO_BECOMING_NOISY` (desconexión de audífonos/Bluetooth).
  void bindBecomingNoisy(Stream<void> stream) {
    _noisySub?.cancel();
    _noisySub = stream.listen((_) {
      if (playbackState.value.playing) unawaited(pause());
    });
  }

  /// Registra el canal JS `audioState` limpiando cualquier controlador previo reemplazado.
  void attachSource(String sourceId, InAppWebViewController controller) {
    final previous = _sources[sourceId];
    if (previous != null && !identical(previous, controller)) {
      previous.removeJavaScriptHandler(handlerName: 'audioState');
      previous.removeJavaScriptHandler(handlerName: BrowserOfflineMusicCache.jsHandlerName);
    }
    _sources[sourceId] = controller;
    BrowserOfflineMusicCache.attachWebViewHandler(
      controller,
      isCurrent: () => identical(_sources[sourceId], controller),
    );
    controller.addJavaScriptHandler(
      handlerName: 'audioState',
      callback: (args) {
        if (identical(_sources[sourceId], controller) && args.isNotEmpty && args.first is Map) {
          _update(sourceId, controller, args.first as Map);
        }
        return null;
      },
    );
  }

  void _update(String sourceId, InAppWebViewController controller, Map data) {
    final playing = data['playing'] == true;
    _audible.mark(sourceId, playing: playing);
    if (sourceId != _sourceId && !playing) return;
    if (data['present'] != true || data['ended'] == true) {
      final isEnded = data['ended'] == true;
      if (_sourceId == sourceId &&
          (_endGraceTimer == null || (isEnded && _autoAdvanceTimer == null))) {
        if (isEnded) {
          playbackState.add(BrowserAudioDataParser.trackTransitionState(playbackState.value));
          _autoAdvanceTimer?.cancel();
          _autoAdvanceTimer = Timer(const Duration(milliseconds: 1600), () async {
            if (_sourceId != sourceId || !identical(_controller, controller)) return;
            await _registry.resumeTab(sourceId);
            if (_sourceId != sourceId || !identical(_controller, controller)) return;
            try {
              await controller.evaluateJavascript(
                source: 'window.__nanoMediaBridge?.autoAdvanceIfEnded?.();',
              );
            } catch (_) {}
          });
        }
        _endGraceTimer?.cancel();
        final graceSec = isEnded ? 25 : 8;
        _endGraceTimer = Timer(Duration(seconds: graceSec), () => clearSource(sourceId));
      }
      return;
    }
    _cancelTimers();
    if (_sourceId != sourceId) ++_commandGeneration;
    _sourceId = sourceId;
    _controller = controller;
    playingTabIdNotifier.value = playing ? sourceId : null;
    final duration = BrowserAudioDataParser.duration(data['duration']);
    final item = BrowserAudioDataParser.toMediaItem(sourceId, data, duration);
    _scheduleMediaItem(item);
    if (playing) BrowserMusicHistoryStore.recordFromAudioPayload(data);
    final nextState = BrowserAudioDataParser.nextPlaybackState(
      current: playbackState.value, data: data, duration: duration,
    );
    if (nextState != null) playbackState.add(nextState);
  }

  /// Coalesce ráfagas de metadatos (título/duración/carátula) en 450 ms para evitar 3–5 posts seguidos.
  void _scheduleMediaItem(MediaItem item) {
    if (mediaItem.value == item || _pendingMediaItem == item) return;
    if (mediaItem.value == null) {
      mediaItem.add(item);
      return;
    }
    _pendingMediaItem = item;
    _mediaItemTimer?.cancel();
    _mediaItemTimer = Timer(const Duration(milliseconds: 450), () {
      _mediaItemTimer = null;
      final pending = _pendingMediaItem;
      _pendingMediaItem = null;
      if (pending != null && mediaItem.value != pending) mediaItem.add(pending);
    });
  }

  /// Limpia la sesión multimedia al cerrarse o reemplazarse la pista activa.
  @override
  void clearSource(String sourceId) {
    _audible.remove(sourceId);
    if (_sourceId != sourceId) return;
    _cancelTimers();
    ++_commandGeneration;
    _sourceId = null;
    _controller = null;
    playingTabIdNotifier.value = null;
    playbackState.add(PlaybackState(processingState: AudioProcessingState.idle));
    mediaItem.add(null);
  }

  /// Desconecta los callbacks JS y limpia la sesión al destruirse la pestaña.
  void detachSource(String sourceId) {
    final removed = _sources.remove(sourceId);
    removed?.removeJavaScriptHandler(handlerName: 'audioState');
    removed?.removeJavaScriptHandler(handlerName: BrowserOfflineMusicCache.jsHandlerName);
    clearSource(sourceId);
  }
}
