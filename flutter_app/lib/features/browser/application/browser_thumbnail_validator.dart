import 'dart:typed_data';
import 'dart:ui' as ui;

/// Valida que una miniatura capturada del WebView contenga contenido visual real.
///
/// - QUÉ HACE: Decodifica el JPEG de miniatura y muestrea píxeles para detectar
///   fotogramas en blanco sólido (comunes en Android antes del primer pintado o
///   sobre superficies de vídeo hardware).
/// - CÓMO FUNCIONA: Muestrea hasta 64 píxeles distribuidos uniformemente y descarta
///   la captura si más del 92% son blanco uniforme (`RGB > 244`), liberando los recursos
///   nativos `ui.Image` inmediatamente.
/// - POR QUÉ: Evita tarjetas blancas vacías en el carrusel 3D y vista de carga.
abstract final class BrowserThumbnailValidator {
  static Future<bool> isUsable(Uint8List bytes) async {
    if (bytes.lengthInBytes < 1500) return false;
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(bytes, targetWidth: 48);
      frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null || data.lengthInBytes < 16) return false;
      final totalPixels = data.lengthInBytes ~/ 4;
      final step = (totalPixels ~/ 64).clamp(1, totalPixels);
      var whiteCount = 0;
      var sampled = 0;
      for (var p = 0; p < totalPixels; p += step) {
        final i = p * 4;
        final r = data.getUint8(i);
        final g = data.getUint8(i + 1);
        final b = data.getUint8(i + 2);
        if (r > 244 && g > 244 && b > 244) whiteCount++;
        sampled++;
      }
      return sampled > 0 && (whiteCount / sampled) < 0.92;
    } catch (_) {
      return false;
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }
}
