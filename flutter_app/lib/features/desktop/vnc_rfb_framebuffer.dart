import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';

/// Política de tamaño del framebuffer X11: 2 píxeles por dp mantienen legible
/// la tipografía/DPI, con tope de 1920 px para acotar copias Raw y bitmaps.
ui.Size desktopFramebufferSize(ui.Size viewport) {
  final longest = viewport.longestSide * 2;
  final factor = longest > 1920 ? 1920 / longest : 1.0;
  return ui.Size(
    (viewport.width * 2 * factor).round().clamp(1, 1920).toDouble(),
    (viewport.height * 2 * factor).round().clamp(1, 1920).toDouble(),
  );
}

/// Gestiona el framebuffer RGBA en memoria y su conversión segura a `ui.Image`.
///
/// Qué hace: mantiene dimensiones (`width`, `height`), el arreglo `pixels`
/// RGBA8888, la generación de frames y las operaciones Raw / CopyRect.
/// Cómo funciona: aplica rectángulos directamente sobre `Uint8List`, maneja
/// solapamientos tipo `memmove` en CopyRect y decodifica snapshots en `ui.Image`
/// con throttling, timeout y liberación inmediata de bitmaps huérfanos.
/// Por qué existe: separa la manipulación de píxeles y memoria GPU del parser
/// de red RFB, evitando fugas nativas de bitmaps de ~3.7 MB.
class VncRfbFramebuffer {
  static const int minDimension = 1;
  static const int maxDimension = 4096;

  int width = 0;
  int height = 0;
  int frameGeneration = 0;
  Uint8List _pixels = Uint8List(0);

  bool _decodingFrame = false;
  bool _framePending = false;

  /// Inicializa el framebuffer con dimensiones validadas (anti-DoS).
  bool initialize(int w, int h) {
    if (!_isValidDimension(w, h)) return false;
    width = w;
    height = h;
    frameGeneration++;
    _pixels = Uint8List(width * height * 4);
    return true;
  }

  /// Redimensiona preservando la región común superior-izquierda cuando el
  /// servidor envía DesktopSize (-223) o ExtendedDesktopSize (-308).
  bool resize(int w, int h) {
    if (!_isValidDimension(w, h)) return false;
    if (w == width && h == height) return true;
    final next = Uint8List(w * h * 4);
    final copyWidth = w < width ? w : width;
    final copyHeight = h < height ? h : height;
    for (var row = 0; row < copyHeight; row++) {
      next.setRange(
        row * w * 4,
        (row * w + copyWidth) * 4,
        _pixels,
        row * width * 4,
      );
    }
    _pixels = next;
    width = w;
    height = h;
    frameGeneration++;
    return true;
  }

  /// Verifica que un rectángulo RFB caiga dentro del framebuffer vigente.
  bool isValidRect(int x, int y, int w, int h) =>
      x + w <= width && y + h <= height;

  /// Copia píxeles BGRX (little-endian de Xvnc) a RGBA8888 opaco sin
  /// asignaciones intermedias por fila o píxel.
  void applyRawRect(int x, int y, int w, int h, Uint8List src, int srcOffset) {
    var di = srcOffset;
    for (var row = 0; row < h; row++) {
      var dst = ((y + row) * width + x) * 4;
      for (var col = 0; col < w; col++) {
        _pixels[dst] = src[di + 2]; // R
        _pixels[dst + 1] = src[di + 1]; // G
        _pixels[dst + 2] = src[di]; // B
        _pixels[dst + 3] = 255; // A
        dst += 4;
        di += 4;
      }
    }
  }

  /// Copia una región dentro del propio framebuffer (scroll/arrastre).
  /// Si origen y destino se solapan con `src < dst`, recorre hacia atrás
  /// como `memmove` para no sobrescribir píxeles antes de leerlos.
  void applyCopyRect(int dstX, int dstY, int w, int h, int srcX, int srcY) {
    final forward = (srcY > dstY) || (srcY == dstY && srcX > dstX);
    if (forward) {
      for (var row = 0; row < h; row++) {
        final srcIdx = ((srcY + row) * width + srcX) * 4;
        final dstIdx = ((dstY + row) * width + dstX) * 4;
        _pixels.setRange(dstIdx, dstIdx + w * 4, _pixels, srcIdx);
      }
      return;
    }
    for (var row = h - 1; row >= 0; row--) {
      final srcIdx = ((srcY + row) * width + srcX) * 4;
      final dstIdx = ((dstY + row) * width + dstX) * 4;
      for (var i = w * 4 - 1; i >= 0; i--) {
        _pixels[dstIdx + i] = _pixels[srcIdx + i];
      }
    }
  }

  /// Decodifica una copia defensiva del framebuffer actual a `ui.Image`.
  /// Evita saturar la cola GPU con decodificaciones concurrentes y descarta
  /// imágenes si la sesión o generación cambió mientras se decodificaba.
  Future<void> emitFrame({
    required int connectionToken,
    required int Function() currentToken,
    required bool Function() isRunning,
    required ValueChanged<ui.Image?> onFrame,
    required ValueChanged<String> onStatus,
    required VoidCallback onScheduleNext,
  }) async {
    if (width == 0 || height == 0 || !isRunning()) return;
    if (_decodingFrame) {
      _framePending = true;
      return;
    }
    _decodingFrame = true;
    final generation = frameGeneration;
    final w = width;
    final h = height;
    try {
      final snapshot = Uint8List.fromList(_pixels);
      final completer = Completer<ui.Image>();
      var timedOut = false;
      ui.decodeImageFromPixels(
        snapshot,
        w,
        h,
        ui.PixelFormat.rgba8888,
        (image) {
          if (timedOut) {
            image.dispose();
          } else {
            completer.complete(image);
          }
        },
        rowBytes: w * 4,
        targetWidth: w,
        targetHeight: h,
        allowUpscaling: false,
      );
      final img = await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          timedOut = true;
          throw TimeoutException('decodeImageFromPixels hung');
        },
      );
      if (isRunning() &&
          connectionToken == currentToken() &&
          generation == frameGeneration) {
        onFrame(img);
      } else {
        img.dispose();
      }
    } catch (e) {
      onStatus('Error decodificando frame: $e');
    } finally {
      if (connectionToken == currentToken()) {
        _decodingFrame = false;
        if (_framePending && isRunning()) {
          _framePending = false;
          onScheduleNext();
        }
      }
    }
  }

  /// Reinicia banderas de decodificación al desconectar.
  void resetDecodeState() {
    _decodingFrame = false;
    _framePending = false;
    frameGeneration++;
  }

  bool _isValidDimension(int w, int h) =>
      w >= minDimension &&
      h >= minDimension &&
      w <= maxDimension &&
      h <= maxDimension;
}
