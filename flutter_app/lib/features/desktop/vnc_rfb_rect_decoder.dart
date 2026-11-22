import 'package:flutter/foundation.dart';

import 'vnc_rfb_buffer.dart';
import 'vnc_rfb_framebuffer.dart';

/// Decodifica rectángulos individuales de un `FramebufferUpdate` RFB.
///
/// Qué hace: calcula los bytes esperados por encoding (`Raw`, `CopyRect`,
/// `DesktopSize`, `ExtendedDesktopSize`) y aplica cada rectángulo sobre
/// [VncRfbFramebuffer].
/// Cómo funciona: lee directamente de [VncRfbBuffer] sin copias intermedias
/// y mantiene los metadatos de pantalla necesarios para `SetDesktopSize`.
/// Por qué existe: mantiene `VncRfbDecoder` compacto y enfocado solo en el
/// enmarcado de mensajes del stream.
class VncRfbRectDecoder {
  bool supportsResize = false;
  int screenCount = 0;
  int screenId = 0;
  int screenFlags = 0;

  void reset() {
    supportsResize = false;
    screenCount = 0;
    screenId = 0;
    screenFlags = 0;
  }

  /// Devuelve el tamaño inicial esperado del payload o `-1` si no se soporta.
  int expectedPayloadBytes(int encoding, int w, int h) {
    switch (encoding) {
      case 0: // Raw
        return w * h * 4;
      case 1: // CopyRect
        return 4;
      case -223: // DesktopSize
        return 0;
      case -308: // ExtendedDesktopSize
        return 4;
      default:
        return -1;
    }
  }

  /// Aplica el rectángulo activo; devuelve `true` si el stream sigue válido
  /// y `false` si hubo un error de protocolo ya notificado.
  bool applyRect({
    required int encoding,
    required int x,
    required int y,
    required int w,
    required int h,
    required int dataNeeded,
    required VncRfbBuffer buf,
    required VncRfbFramebuffer fb,
    required VoidCallback onPixelsModified,
    required VoidCallback onDesktopSizeChanged,
    required void Function(bool accepted, int code) onResizeReply,
    required ValueChanged<String?> onProtocolError,
  }) {
    if (encoding == 0) {
      if (!fb.isValidRect(x, y, w, h)) {
        onProtocolError('Rectángulo RFB fuera del framebuffer vigente.');
        return false;
      }
      fb.applyRawRect(x, y, w, h, buf.rawBytes, buf.readPosition);
      onPixelsModified();
      buf.consume(dataNeeded);
      return true;
    }
    if (encoding == 1) {
      final rectData = buf.byteDataView(0, 4);
      final srcX = rectData.getUint16(0);
      final srcY = rectData.getUint16(2);
      if (!fb.isValidRect(x, y, w, h) || !fb.isValidRect(srcX, srcY, w, h)) {
        onProtocolError('Rectángulo RFB fuera del framebuffer vigente.');
        return false;
      }
      fb.applyCopyRect(x, y, w, h, srcX, srcY);
      onPixelsModified();
      buf.consume(4);
      return true;
    }
    if (encoding == -223) {
      if (!fb.resize(w, h)) {
        onProtocolError('Tamaño RFB no admitido: ${w}x$h');
        return false;
      }
      onDesktopSizeChanged();
      return true;
    }
    // ExtendedDesktopSize (-308): si el servidor rechaza la petición del
    // cliente (x == 1 && y != 0), conservamos dimensiones actuales.
    final rejected = x == 1 && y != 0;
    if (!rejected) {
      screenCount = buf.byteAt(0);
      if (screenCount == 1) {
        final screen = ByteData.sublistView(
          buf.rawBytes,
          buf.readPosition + 4,
          buf.readPosition + 20,
        );
        screenId = screen.getUint32(0);
        screenFlags = screen.getUint32(12);
      }
      supportsResize = true;
      if (!fb.resize(w, h)) {
        onProtocolError('Tamaño RFB no admitido: ${w}x$h');
        return false;
      }
    }
    buf.consume(dataNeeded);
    if (x == 1) onResizeReply(!rejected, y);
    onDesktopSizeChanged();
    return true;
  }
}
