import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';

import 'vnc_rfb_buffer.dart';
import 'vnc_rfb_decoder.dart';
import 'vnc_rfb_framebuffer.dart';
import 'vnc_rfb_handshake.dart';

/// Coordina el buffer TCP, el framebuffer y la transición handshake -> decoder.
///
/// Qué hace: recibe chunks TCP en [VncRfbBuffer], los enruta por
/// [VncRfbHandshake] hasta `ServerInit` y luego por [VncRfbDecoder],
/// administrando además el [VncRfbFramebuffer].
/// Cómo funciona: encapsula `_stage`, `_buffer` y `_fb` junto con los callbacks
/// de sesión para que `VncClient` solo gestione socket, timers e input.
class VncRfbProtocol {
  final String password;
  final bool Function() isRunning;
  final void Function(List<int>) sendBytes;
  final ValueChanged<String> onStatus;
  final void Function(String, {bool notifyDisconnected}) onHandshakeFail;
  final void Function(VncServerInitInfo) onServerInit;
  final VoidCallback onFramebufferUpdateComplete;
  final ValueChanged<bool> onPixelsReady;
  final VoidCallback onDesktopSizeChanged;
  final void Function(bool accepted, int code) onResizeReply;
  final ValueChanged<String?> onProtocolError;

  final _buffer = VncRfbBuffer();
  final _fb = VncRfbFramebuffer();
  final _handshake = VncRfbHandshake();
  final _decoder = VncRfbDecoder();
  VncRfbStage _stage = VncRfbStage.version;

  VncRfbProtocol({
    required this.password,
    required this.isRunning,
    required this.sendBytes,
    required this.onStatus,
    required this.onHandshakeFail,
    required this.onServerInit,
    required this.onFramebufferUpdateComplete,
    required this.onPixelsReady,
    required this.onDesktopSizeChanged,
    required this.onResizeReply,
    required this.onProtocolError,
  });

  int get fbWidth => _fb.width;
  int get fbHeight => _fb.height;
  bool get supportsDesktopResize =>
      _decoder.rects.supportsResize && _decoder.rects.screenCount == 1;
  int get screenId => _decoder.rects.screenId;
  int get screenFlags => _decoder.rects.screenFlags;

  void disableResize() => _decoder.rects.supportsResize = false;

  void reset() {
    _buffer.reset();
    _fb.resetDecodeState();
    _handshake.reset();
    _decoder.reset();
    _stage = VncRfbStage.version;
  }

  /// Inicializa el framebuffer tras `ServerInit`.
  bool initFramebuffer(int width, int height) => _fb.initialize(width, height);

  /// Emite una copia decodificada del framebuffer actual.
  Future<void> emitFrame({
    required int connectionToken,
    required int Function() currentToken,
    required ValueChanged<ui.Image?> onFrame,
    required VoidCallback onScheduleNext,
  }) =>
      _fb.emitFrame(
        connectionToken: connectionToken,
        currentToken: currentToken,
        isRunning: isRunning,
        onFrame: onFrame,
        onStatus: onStatus,
        onScheduleNext: onScheduleNext,
      );

  /// Acumula [data] y procesa handshake o mensajes RFB disponibles.
  void feed(Uint8List data) {
    _buffer.append(data);
    if (_stage != VncRfbStage.ready) {
      _stage = _handshake.step(
        stage: _stage,
        buf: _buffer,
        password: password,
        sendBytes: sendBytes,
        onStatus: onStatus,
        onFail: onHandshakeFail,
        onServerInit: onServerInit,
      );
    }
    if (_stage == VncRfbStage.ready) {
      _decoder.handleMessages(
        buf: _buffer,
        fb: _fb,
        isRunning: isRunning,
        onFramebufferUpdateComplete: onFramebufferUpdateComplete,
        onPixelsReady: onPixelsReady,
        onDesktopSizeChanged: onDesktopSizeChanged,
        onResizeReply: onResizeReply,
        onProtocolError: onProtocolError,
      );
    }
  }
}
