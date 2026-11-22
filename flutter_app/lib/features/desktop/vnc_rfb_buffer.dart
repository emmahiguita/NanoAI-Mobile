import 'dart:typed_data';

/// Buffer continuo de lectura para el flujo TCP del protocolo RFB/VNC.
///
/// Qué hace: acumula chunks TCP entrantes en un único `Uint8List` con puntero
/// lógico de lectura (`_readPos`) y fin de datos válidos (`_end`).
/// Cómo funciona: evita desplazamientos `O(N)` en cada paquete avanzando solo
/// `_readPos`; compacta cuando `_readPos > 256 KB` y crece de forma amortizada
/// (doblando capacidad) cuando el espacio restante no alcanza.
/// Por qué existe: en frames grandes (~3.7 MB), copiar listas en cada chunk
/// saturaba el main isolate y provocaba ANRs.
class VncRfbBuffer {
  static const int _compactThresholdBytes = 262144; // 256 KB
  static const int _initialCapacityBytes = 64 * 1024; // 64 KB

  Uint8List _rawBuf = Uint8List(0);
  int _readPos = 0;
  int _end = 0;

  /// Cantidad de bytes aún no consumidos disponibles para leer.
  int get availableBytes => _end - _readPos;

  /// Agrega un nuevo chunk TCP al final del buffer, compactando o
  /// redimensionando solo cuando es necesario.
  void append(Uint8List data) {
    if (data.isEmpty) return;

    // Compactación real (copia nueva, no vista) para liberar memoria de
    // buffers grandes previos y evitar RangeError al recalcular índices.
    if (_readPos > _compactThresholdBytes) {
      final newLen = _end - _readPos;
      final compact = Uint8List(newLen);
      compact.setRange(0, newLen, _rawBuf, _readPos);
      _rawBuf = compact;
      _readPos = 0;
      _end = newLen;
    }

    final avail = availableBytes;
    final needed = avail + data.length;
    if (needed > _rawBuf.length - _readPos) {
      var cap = _rawBuf.isEmpty ? _initialCapacityBytes : _rawBuf.length;
      while (cap < needed) {
        cap *= 2;
      }
      // Capturamos `avail` antes de reiniciar `_readPos = 0` para mantener
      // `_end` sincronizado y no dejar huecos de ceros ni perder bytes.
      final newBuf = Uint8List(cap);
      newBuf.setRange(0, avail, _rawBuf, _readPos);
      _rawBuf = newBuf;
      _readPos = 0;
      _end = avail;
    }

    _rawBuf.setRange(_end, _end + data.length, data);
    _end += data.length;
  }

  /// Lee un byte sin consumirlo en el desplazamiento relativo [offset].
  int byteAt(int offset) => _rawBuf[_readPos + offset];

  /// Crea una vista `ByteData` de solo lectura relativa a `_readPos`.
  ByteData byteDataView(int offset, int length) {
    final start = _readPos + offset;
    return ByteData.sublistView(_rawBuf, start, start + length);
  }

  /// Devuelve una copia independiente de [length] bytes desde [offset].
  Uint8List copyBytes(int offset, int length) {
    final start = _readPos + offset;
    return Uint8List.fromList(_rawBuf.sublist(start, start + length));
  }

  /// Exposición controlada del respaldo interno y el inicio absoluto para
  /// rutinas críticas de píxeles que leen directo sin asignar sub-listas.
  Uint8List get rawBytes => _rawBuf;
  int get readPosition => _readPos;

  /// Avanza el cursor de lectura tras procesar [count] bytes.
  void consume(int count) {
    _readPos += count;
    if (_readPos > _end) _readPos = _end;
  }

  /// Libera el buffer completo al desconectar la sesión.
  void reset() {
    _rawBuf = Uint8List(0);
    _readPos = 0;
    _end = 0;
  }
}
