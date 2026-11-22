import 'dart:convert';
import 'dart:typed_data';

/// Constructores de paquetes binarios salientes del cliente RFB 3.8.
///
/// Qué hace: serializa mensajes del cliente hacia el servidor VNC
/// (`SetPixelFormat`, `SetEncodings`, `FramebufferUpdateRequest`, eventos de
/// puntero/teclado, portapapeles `ClientCutText` y `SetDesktopSize`).
/// Cómo funciona: cada función devuelve un `Uint8List` listo para escribirse
/// en el socket TCP respetando el orden big-endian de la especificación RFB.
/// Por qué existe: separa el formato de paquetes salientes del handshake y
/// de la gestión de red en `VncClient`.
class VncRfbMessages {
  const VncRfbMessages._();

  static Uint8List setPixelFormat() {
    final buf = ByteData(20);
    buf.setUint8(0, 0); // SetPixelFormat
    buf.setUint8(4, 32); // bpp
    buf.setUint8(5, 24); // depth
    buf.setUint8(6, 0); // little-endian
    buf.setUint8(7, 1); // true color
    buf.setUint16(8, 255);
    buf.setUint16(10, 255);
    buf.setUint16(12, 255);
    buf.setUint8(14, 16);
    buf.setUint8(15, 8);
    buf.setUint8(16, 0);
    return buf.buffer.asUint8List();
  }

  static Uint8List setEncodings() {
    final buf = ByteData(4 + 4 * 4);
    buf.setUint8(0, 2); // SetEncodings
    buf.setUint16(2, 4);
    buf.setInt32(4, 0, Endian.big); // Raw
    buf.setInt32(8, 1, Endian.big); // CopyRect
    buf.setInt32(12, -223, Endian.big); // DesktopSize
    buf.setInt32(16, -308, Endian.big); // ExtendedDesktopSize
    return buf.buffer.asUint8List();
  }

  static Uint8List framebufferUpdateRequest(
    int x,
    int y,
    int w,
    int h,
    bool incremental,
  ) {
    final buf = ByteData(10);
    buf.setUint8(0, 3);
    buf.setUint8(1, incremental ? 1 : 0);
    buf.setUint16(2, x);
    buf.setUint16(4, y);
    buf.setUint16(6, w);
    buf.setUint16(8, h);
    return buf.buffer.asUint8List();
  }

  static Uint8List pointerEvent(int x, int y, int buttonMask) {
    final buf = ByteData(6);
    buf.setUint8(0, 5);
    buf.setUint8(1, buttonMask);
    buf.setUint16(2, x);
    buf.setUint16(4, y);
    return buf.buffer.asUint8List();
  }

  static Uint8List keyEvent(int keysym, bool down) {
    final buf = ByteData(8);
    buf.setUint8(0, 4);
    buf.setUint8(1, down ? 1 : 0);
    buf.setUint32(4, keysym);
    return buf.buffer.asUint8List();
  }

  static Uint8List clientCutText(String text) {
    final bytes = utf8.encode(text);
    final buf = ByteData(8 + bytes.length);
    buf.setUint8(0, 6);
    buf.setUint32(4, bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      buf.setUint8(8 + i, bytes[i]);
    }
    return buf.buffer.asUint8List();
  }

  static Uint8List setDesktopSize(
    int width,
    int height,
    int screenId,
    int screenFlags,
  ) {
    final message = ByteData(24);
    message.setUint8(0, 251);
    message.setUint16(2, width);
    message.setUint16(4, height);
    message.setUint8(6, 1);
    message.setUint32(8, screenId);
    message.setUint16(16, width);
    message.setUint16(18, height);
    message.setUint32(20, screenFlags);
    return message.buffer.asUint8List();
  }
}
