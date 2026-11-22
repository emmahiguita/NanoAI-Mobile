import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';

import 'vnc_rfb_handshake.dart';
import 'vnc_rfb_keepalive.dart';
import 'vnc_rfb_messages.dart';
import 'vnc_rfb_protocol.dart';

export 'vnc_rfb_framebuffer.dart' show desktopFramebufferSize;

/// Cliente RFB/VNC en Dart puro orquestado por componentes SOLID.
///
/// Qué hace: gestiona la conexión TCP, el ciclo de vida de la sesión VNC y
/// el envío de eventos de puntero, teclado, portapapeles y resize.
/// Cómo funciona: delega protocolo/buffer/framebuffer ([VncRfbProtocol]),
/// paquetes salientes ([VncRfbMessages]) y timers ([VncRfbKeepalive]).
class VncClient {
  final String host;
  final int port;
  final String password;
  final ValueChanged<ui.Image?>? onFrame;
  final ValueChanged<String>? onStatus;
  final VoidCallback? onDisconnected;
  final VoidCallback? onDesktopSizeChanged;

  late final VncRfbProtocol _protocol = VncRfbProtocol(
    password: password,
    isRunning: () => _running,
    sendBytes: (b) => _socket?.add(b),
    onStatus: _status,
    onHandshakeFail: (msg, {bool notifyDisconnected = false}) =>
        _failConnection(msg, notify: notifyDisconnected),
    onServerInit: _onServerInit,
    onFramebufferUpdateComplete: () {
      _updatePending = false;
      _keepalive.markFrameReceived();
    },
    onPixelsReady: (hasPixels) {
      if (hasPixels) _schedulePresent();
      _requestUpdate(true);
    },
    onDesktopSizeChanged: () => onDesktopSizeChanged?.call(),
    onResizeReply: (ok, code) {
      if (!ok) _status('El servidor rechazó el tamaño (código $code); ajuste visual activo.');
      _keepalive.finishResize(ok);
    },
    onProtocolError: (msg) => _failConnection(msg ?? ''),
  );
  final _keepalive = VncRfbKeepalive();

  Socket? _socket;
  StreamSubscription<Uint8List>? _sub;
  bool _running = false;
  bool _initialized = false;
  int _connectionToken = 0;
  String _desktopName = '';
  bool _updatePending = false;

  VncClient({
    required this.host,
    required this.port,
    this.password = '',
    this.onFrame,
    this.onStatus,
    this.onDisconnected,
    this.onDesktopSizeChanged,
  });

  bool get isRunning => _running;
  bool get isInitialized => _initialized;
  int get fbWidth => _protocol.fbWidth;
  int get fbHeight => _protocol.fbHeight;
  String get desktopName => _desktopName;
  bool get supportsDesktopResize => _protocol.supportsDesktopResize;

  Future<bool> connect() async {
    if (_running) return true;
    final token = ++_connectionToken;
    try {
      _status('Conectando a $host:$port...');
      final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 8));
      if (token != _connectionToken) { socket.destroy(); return false; }
      _socket = socket..setOption(SocketOption.tcpNoDelay, true);
      _running = true;
      _sub = _socket!.listen(
        (data) { if (token == _connectionToken) _onData(data); },
        onError: (Object e) { if (token == _connectionToken) _failConnection('Socket error: $e'); },
        onDone: () { if (token == _connectionToken) _failConnection('Conexión cerrada por el servidor'); },
        cancelOnError: false,
      );
      return true;
    } catch (e) {
      if (token != _connectionToken) return false;
      _status('Error conexión: $e');
      disconnect();
      return false;
    }
  }

  void disconnect() {
    _connectionToken++;
    _running = false;
    _initialized = false;
    _keepalive.reset();
    _sub?.cancel();
    _sub = null;
    _socket?.destroy();
    _socket = null;
    _protocol.reset();
    _updatePending = false;
  }

  void sendPointerEvent(int x, int y, int buttonMask) => _send(
        VncRfbMessages.pointerEvent(x.clamp(0, fbWidth - 1), y.clamp(0, fbHeight - 1), buttonMask),
      );

  Future<bool> resizeDesktop(int width, int height) async {
    if (!_initialized || !_running || !supportsDesktopResize ||
        _keepalive.isResizeInFlight || width < 1 || height < 1 ||
        width > 4096 || height > 4096) { return false; }
    if (width == fbWidth && height == fbHeight) return true;
    final future = _keepalive.beginResize(onTimeout: () {
      _protocol.disableResize();
      _status('Sin respuesta al cambio de tamaño; se conserva el ajuste visual.');
    });
    _send(VncRfbMessages.setDesktopSize(width, height, _protocol.screenId, _protocol.screenFlags));
    return future;
  }

  void sendKeyEvent(int keysym, bool down) => _send(VncRfbMessages.keyEvent(keysym, down));

  void sendClientCutText(String text) {
    if (text.isNotEmpty) _send(VncRfbMessages.clientCutText(text));
  }

  void _send(Uint8List bytes) {
    if (_initialized && _running) _socket?.add(bytes);
  }

  void _onData(Uint8List data) {
    if (!_running) return;
    try {
      _protocol.feed(data);
    } catch (e) {
      _failConnection('Error protocolo: $e');
    }
  }

  void _onServerInit(VncServerInitInfo info) {
    if (!_protocol.initFramebuffer(info.width, info.height)) {
      _failConnection('Framebuffer fuera del límite admitido: ${info.width}x${info.height}');
      return;
    }
    _desktopName = info.desktopName;
    _status('Framebuffer: ${fbWidth}x$fbHeight, depth=${info.depth}, "$_desktopName"');
    _initialized = true;
    _keepalive.startHeartbeat(
      isActive: () => _running && _initialized,
      onRequestUpdate: _requestUpdate,
      onTimeout: () => _failConnection('Heartbeat timeout — sin frames en 60s'),
    );
    _socket?.add(VncRfbMessages.setPixelFormat());
    _socket?.add(VncRfbMessages.setEncodings());
    _requestUpdate(false);
  }

  void _schedulePresent() {
    _keepalive.schedulePresent(
      canPresent: () => _running && _initialized && onFrame != null,
      onEmit: () => _protocol.emitFrame(
        connectionToken: _connectionToken,
        currentToken: () => _connectionToken,
        onFrame: (img) => onFrame?.call(img),
        onScheduleNext: _schedulePresent,
      ),
    );
  }

  void _requestUpdate(bool incremental, {bool force = false}) {
    if (_socket == null || !_running || (_updatePending && !force)) return;
    _updatePending = true;
    _socket!.add(VncRfbMessages.framebufferUpdateRequest(0, 0, fbWidth, fbHeight, incremental));
  }

  void _status(String msg) {
    debugPrint('[vnc] $msg');
    onStatus?.call(msg);
  }

  void _failConnection(String msg, {bool notify = true}) {
    if (msg.isNotEmpty) _status(msg);
    disconnect();
    if (notify) onDisconnected?.call();
  }
}
