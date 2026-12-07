// browser_audio_handler_commands.part.dart — Transporte MediaSession y envío de órdenes JS.
//
// QUÉ HACE:
// Ejecuta las órdenes nativas `play`, `pause`, `seek`, `skipToNext`, `skipToPrevious`, `stop` y
// `onTaskRemoved` sobre `BrowserAudioHandler`, reanudando siempre mediante `_registry.resumeTab`.
//
// POR QUÉ EXISTE:
// Mantiene `browser_audio_handler.dart` por debajo de 199 líneas separando ingesta de telemetría
// y despacho de comandos salientes (SRP).

part of 'browser_audio_handler.dart';

mixin _BrowserAudioCommandsMixin on BaseAudioHandler {
  BrowserWebViewRegistry get _registry;
  String? get _sourceId;
  InAppWebViewController? get _controller;
  int get _commandGeneration;
  ValueNotifier<String?> get playingTabIdNotifier;
  StreamSubscription<void>? _noisySub;

  void _cancelTimers();
  void clearSource(String sourceId);

  Future<void> _sendCommand(String action, [double? position]) async {
    final controller = _controller;
    final source = _sourceId;
    final generation = _commandGeneration;
    if (controller == null || source == null) return;
    try {
      _cancelTimers();
      if (action == 'play' || action == 'next' || action == 'previous') {
        await _registry.resumeTab(source);
      }
      if (generation != _commandGeneration) return;
      await controller.evaluateJavascript(
        source: 'window.__nanoMediaBridge?.command(${jsonEncode(action)}, ${jsonEncode(position)});',
      );
    } catch (error) {
      debugPrint('[browser-audio] Acción $action falló: $error');
      if (generation == _commandGeneration) clearSource(source);
    }
  }

  @override
  Future<void> play() async {
    playbackState.add(BrowserAudioDataParser.toggledState(playbackState.value, true));
    if (_sourceId != null) playingTabIdNotifier.value = _sourceId;
    await _sendCommand('play');
  }

  @override
  Future<void> pause() async {
    _cancelTimers();
    playbackState.add(BrowserAudioDataParser.toggledState(playbackState.value, false));
    playingTabIdNotifier.value = null;
    await _sendCommand('pause');
  }

  @override
  Future<void> seek(Duration position) => _sendCommand('seek', position.inMilliseconds / 1000);
  @override
  Future<void> skipToNext() => _sendCommand('next');
  @override
  Future<void> skipToPrevious() => _sendCommand('previous');

  @override
  Future<void> stop() async {
    final source = _sourceId;
    await _sendCommand('pause');
    if (source != null) clearSource(source);
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
    await _noisySub?.cancel();
    _noisySub = null;
  }
}
