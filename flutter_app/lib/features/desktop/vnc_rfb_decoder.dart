import 'package:flutter/foundation.dart';

import 'vnc_rfb_buffer.dart';
import 'vnc_rfb_framebuffer.dart';
import 'vnc_rfb_rect_decoder.dart';

/// Máquina de estados incremental para mensajes entrantes RFB (estado `ready`).
///
/// Qué hace: enmarca los mensajes del servidor (`FramebufferUpdate`,
/// `SetColourMapEntries`, `Bell`, `ServerCutText`) y coordina la lectura
/// incremental de rectángulos sin bloquear el isolate UI.
/// Cómo funciona: consume cada cabecera una sola vez; si un chunk TCP trae
/// datos parciales, guarda el estado en curso y delega el dibujado de cada
/// rectángulo completo a [VncRfbRectDecoder].
/// Por qué existe: evita giros infinitos síncronos en chunks grandes (~3.7 MB)
/// y mantiene `VncClient` por debajo de 200 líneas.
class VncRfbDecoder {
  static const Map<int, int> _msgHeaderBytes = {0: 3, 1: 5, 2: 0, 3: 7};

  final rects = VncRfbRectDecoder();

  int _msgType = 0;
  int _msgBytesNeeded = 0;
  int _colourEntriesLeft = 0;
  int _rectsTotal = 0;
  int _rectsProcessed = 0;
  bool _rectActive = false;
  int _rectX = 0, _rectY = 0, _rectW = 0, _rectH = 0, _rectEncoding = 0;
  int _rectDataNeeded = 0;
  bool _updateHasPixels = false;

  void reset() {
    rects.reset();
    _msgType = 0;
    _msgBytesNeeded = 0;
    _colourEntriesLeft = 0;
    _rectsTotal = 0;
    _rectsProcessed = 0;
    _rectActive = false;
    _rectDataNeeded = 0;
    _updateHasPixels = false;
  }

  /// Procesa todos los mensajes completos disponibles en [buf].
  void handleMessages({
    required VncRfbBuffer buf,
    required VncRfbFramebuffer fb,
    required bool Function() isRunning,
    required VoidCallback onFramebufferUpdateComplete,
    required ValueChanged<bool> onPixelsReady,
    required VoidCallback onDesktopSizeChanged,
    required void Function(bool accepted, int code) onResizeReply,
    required ValueChanged<String?> onProtocolError,
  }) {
    while (buf.availableBytes > 0 && isRunning()) {
      if (_colourEntriesLeft > 0) {
        if (buf.availableBytes < 6) return;
        buf.consume(6);
        _colourEntriesLeft--;
        continue;
      }

      if (_msgBytesNeeded == 0) {
        _msgType = buf.byteAt(0);
        buf.consume(1);
        final needed = _msgHeaderBytes[_msgType];
        if (needed == null) {
          debugPrint('[vnc] Unknown msg type: $_msgType');
          onProtocolError(null);
          return;
        }
        _msgBytesNeeded = needed;
      }

      if (_msgBytesNeeded > 0 && buf.availableBytes < _msgBytesNeeded) return;

      if (_msgType == 0) {
        _handleFramebufferUpdate(
          buf, fb, isRunning, onFramebufferUpdateComplete,
          onPixelsReady, onDesktopSizeChanged, onResizeReply, onProtocolError,
        );
      } else if (_msgType == 1) {
        _colourEntriesLeft = buf.byteDataView(0, 5).getUint16(3);
        buf.consume(5);
        _msgBytesNeeded = 0;
      } else if (_msgType == 2) {
        _msgBytesNeeded = 0;
      } else if (_msgType == 3) {
        _handleServerCutText(buf);
      } else {
        buf.consume(_msgBytesNeeded);
        _msgBytesNeeded = 0;
      }
      // Si un mensaje largo quedó esperando bytes TCP, salimos del bucle.
      if (_msgBytesNeeded != 0) break;
    }
  }

  void _handleFramebufferUpdate(
    VncRfbBuffer buf,
    VncRfbFramebuffer fb,
    bool Function() isRunning,
    VoidCallback onComplete,
    ValueChanged<bool> onPixelsReady,
    VoidCallback onDesktopSizeChanged,
    void Function(bool accepted, int code) onResizeReply,
    ValueChanged<String?> onProtocolError,
  ) {
    if (_rectsTotal == 0) {
      if (buf.availableBytes < 3) {
        _msgBytesNeeded = 3;
        return;
      }
      _rectsTotal = buf.byteDataView(0, 3).getUint16(1);
      _rectsProcessed = 0;
      _rectActive = false;
      _updateHasPixels = false;
      buf.consume(3);
      _msgBytesNeeded = 0;
    }

    while (_rectsProcessed < _rectsTotal && isRunning()) {
      if (!_rectActive) {
        if (buf.availableBytes < 12) {
          _msgBytesNeeded = 12;
          return;
        }
        final rectBb = buf.byteDataView(0, 12);
        _rectX = rectBb.getUint16(0);
        _rectY = rectBb.getUint16(2);
        _rectW = rectBb.getUint16(4);
        _rectH = rectBb.getUint16(6);
        _rectEncoding = rectBb.getInt32(8);
        buf.consume(12);
        _rectActive = true;
        _rectDataNeeded = rects.expectedPayloadBytes(_rectEncoding, _rectW, _rectH);
        if (_rectDataNeeded < 0) {
          debugPrint('[vnc] Encoding no soportado: $_rectEncoding');
          onProtocolError(null);
          return;
        }
      }

      if (_rectEncoding == -308) {
        if (buf.availableBytes < 4) {
          _msgBytesNeeded = 4;
          return;
        }
        _rectDataNeeded = 4 + buf.byteAt(0) * 16;
      }
      if (buf.availableBytes < _rectDataNeeded) {
        _msgBytesNeeded = _rectDataNeeded;
        return;
      }

      final ok = rects.applyRect(
        encoding: _rectEncoding,
        x: _rectX,
        y: _rectY,
        w: _rectW,
        h: _rectH,
        dataNeeded: _rectDataNeeded,
        buf: buf,
        fb: fb,
        onPixelsModified: () => _updateHasPixels = true,
        onDesktopSizeChanged: onDesktopSizeChanged,
        onResizeReply: onResizeReply,
        onProtocolError: onProtocolError,
      );
      if (!ok) return;
      _rectsProcessed++;
      _rectActive = false;
    }

    _rectsTotal = 0;
    _msgBytesNeeded = 0;
    onComplete();
    if (_rectsProcessed == 0) return;
    onPixelsReady(_updateHasPixels);
  }

  void _handleServerCutText(VncRfbBuffer buf) {
    if (buf.availableBytes < 7) return;
    final len = buf.byteDataView(0, 7).getUint32(3);
    if (buf.availableBytes < 7 + len) return;
    buf.consume(7 + len);
    _msgBytesNeeded = 0;
  }
}
