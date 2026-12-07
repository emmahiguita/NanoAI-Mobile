import 'dart:math' as math;
import 'dart:typed_data';

/// Codificador/decodificador WAV PCM 16kHz en memoria y segmentador de párrafos largos.
///
/// QUÉ HACE:
/// 1. Empaqueta muestras `PCM16 16kHz mono` en un contenedor RIFF WAVE válido sin tocar disco.
/// 2. Convierte cualquier WAV lineal (44.1/48 kHz, mono/estéreo) a `PCM16 16kHz mono`.
/// 3. Segmenta intervenciones largas (> 24s) en valles de silencio para evitar truncamiento de 30s.
/// 4. Ensambla sub-tokens de transcripción en vivo sin partir sílabas con espacios falsos.
///
/// CÓMO FUNCIONA:
/// Opera íntegramente sobre `ByteData` / `Uint8List` en memoria lineal $O(n)$.
///
/// POR QUÉ EXISTE:
/// Permite transcribir párrafos extensos y notas de voz tanto en Cloud ASR como en Whisper FFI.
abstract final class NanoPcmWavEncoder {
  static const int sampleRate = 16000;
  static const int bytesPerSecond = sampleRate * 2; // 32000 bytes/s

  /// Envuelve bytes `PCM16 LE 16kHz mono` con su cabecera RIFF WAVE canónica de 44 bytes.
  static Uint8List encodePcm16kMonoWav(Uint8List pcm16k) => encodeWav(pcm16k);

  /// Envuelve bytes `PCM16 LE mono` a [sampleRate] Hz con su cabecera RIFF WAVE de 44 bytes.
  /// Añadido para TTS neural de escritorio (24 kHz de Sherpa/OpenAI) — auditoría V02.
  static Uint8List encodeWav(Uint8List pcm, {int sampleRate = sampleRate}) {
    final dataLen = pcm.length & ~1;
    final bytesPerSec = sampleRate * 2;
    final out = Uint8List(44 + dataLen);
    final bd = ByteData.sublistView(out);
    const riff = [0x52, 0x49, 0x46, 0x46]; // "RIFF"
    const wave = [0x57, 0x41, 0x56, 0x45]; // "WAVE"
    const fmt = [0x66, 0x6D, 0x74, 0x20]; // "fmt "
    const data = [0x64, 0x61, 0x74, 0x61]; // "data"
    out.setRange(0, 4, riff);
    bd.setUint32(4, 36 + dataLen, Endian.little);
    out.setRange(8, 12, wave);
    out.setRange(12, 16, fmt);
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little); // PCM lineal
    bd.setUint16(22, 1, Endian.little); // Mono
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, bytesPerSec, Endian.little);
    bd.setUint16(32, 2, Endian.little); // BlockAlign
    bd.setUint16(34, 16, Endian.little); // BitsPerSample
    out.setRange(36, 40, data);
    bd.setUint32(40, dataLen, Endian.little);
    out.setRange(44, 44 + dataLen, pcm);
    return out;
  }

  /// Extrae y remuestrea un archivo WAV PCM 16-bit arbitrario a `PCM16 16kHz mono`.
  static Uint8List? decodeWavToPcm16kMono(Uint8List wavBytes) {
    if (wavBytes.length < 44) return null;
    final bd = ByteData.sublistView(wavBytes);
    if (bd.getUint32(0, Endian.big) != 0x52494646 ||
        bd.getUint32(8, Endian.big) != 0x57415645) {
      return null;
    }
    var offset = 12;
    var channels = 1;
    var srcRate = sampleRate;
    var bits = 16;
    var dataStart = -1;
    var dataLen = 0;

    while (offset + 8 <= wavBytes.length) {
      final id = bd.getUint32(offset, Endian.big);
      final size = bd.getUint32(offset + 4, Endian.little);
      final body = offset + 8;
      if (id == 0x666D7420 && body + 16 <= wavBytes.length) {
        final audioFmt = bd.getUint16(body, Endian.little);
        if (audioFmt != 1) return null;
        channels = bd.getUint16(body + 2, Endian.little).clamp(1, 8);
        srcRate = bd.getUint32(body + 4, Endian.little);
        bits = bd.getUint16(body + 14, Endian.little);
      } else if (id == 0x64617461) {
        dataStart = body;
        dataLen = math.min(size, wavBytes.length - body);
        break;
      }
      offset = body + size + (size.isOdd ? 1 : 0);
    }
    if (dataStart < 0 || dataLen < 2 || bits != 16 || srcRate <= 0) return null;
    if (channels == 1 && srcRate == sampleRate) {
      return Uint8List.sublistView(wavBytes, dataStart, dataStart + (dataLen & ~1));
    }

    final frameBytes = channels * 2;
    final totalFrames = dataLen ~/ frameBytes;
    if (totalFrames <= 0) return null;
    final outFrames = ((totalFrames * sampleRate) / srcRate).round();
    final out = Uint8List(outFrames * 2);
    final outBd = ByteData.sublistView(out);
    for (var i = 0; i < outFrames; i++) {
      final srcIdx = ((i * srcRate) ~/ sampleRate).clamp(0, totalFrames - 1);
      final base = dataStart + srcIdx * frameBytes;
      var sum = 0;
      for (var c = 0; c < channels; c++) {
        sum += bd.getInt16(base + c * 2, Endian.little);
      }
      outBd.setInt16(i * 2, (sum ~/ channels).clamp(-32768, 32767), Endian.little);
    }
    return out;
  }

  /// Divide bloques largos (> [maxSeconds]) buscando pausas naturales para no truncar a 30s.
  static List<Uint8List> splitPcm16AtSilence(Uint8List pcm16k, {int maxSeconds = 24}) {
    final cleanLen = pcm16k.length & ~1;
    final maxBytes = maxSeconds * bytesPerSecond;
    if (cleanLen <= maxBytes) return [Uint8List.sublistView(pcm16k, 0, cleanLen)];

    final minSearchBytes = (maxSeconds - 8).clamp(8, maxSeconds) * bytesPerSecond;
    const winBytes = 3200; // 100 ms
    final chunks = <Uint8List>[];
    var start = 0;
    final bd = ByteData.sublistView(pcm16k);

    while (start < cleanLen) {
      final remaining = cleanLen - start;
      if (remaining <= maxBytes) {
        chunks.add(Uint8List.sublistView(pcm16k, start, cleanLen));
        break;
      }
      var bestCut = start + maxBytes;
      var minEnergy = double.infinity;
      final searchFrom = start + minSearchBytes;
      final searchTo = start + maxBytes - winBytes;
      for (var pos = searchFrom; pos <= searchTo; pos += winBytes ~/ 2) {
        var energy = 0.0;
        for (var i = pos; i < pos + winBytes; i += 4) {
          final s = bd.getInt16(i, Endian.little);
          energy += s * s;
        }
        if (energy < minEnergy) {
          minEnergy = energy;
          bestCut = pos + (winBytes ~/ 2);
        }
      }
      bestCut &= ~1;
      chunks.add(Uint8List.sublistView(pcm16k, start, bestCut));
      start = bestCut;
    }
    return chunks;
  }

  /// Une sub-tokens de Gemini Live respetando espacios nativos sin partir palabras en sílabas.
  static void appendLiveTranscriptToken(StringBuffer buffer, String rawToken) {
    if (rawToken.isEmpty) return;
    if (buffer.isEmpty) {
      buffer.write(rawToken.trimLeft());
      return;
    }
    buffer.write(rawToken);
  }
}
