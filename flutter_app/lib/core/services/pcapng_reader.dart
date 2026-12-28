// pcapng_reader.dart — Decodificador streaming de bloques PCAPNG en Dart puro.
// QUÉ HACE: Recorre archivos PCAPNG (SHB, IDB, EPB, SPB) extrayendo paquetes crudos,
//   linkType por interfaz y opciones de comentario/atribución (p. ej. PCAPdroid dump_extensions).
// CÓMO FUNCIONA: Detecta endianness desde el byte-order magic del Section Header Block
//   (0x1a2b3c4d), valida longitudes de bloque alineadas a 4 bytes y evita bucles infinitos.
// POR QUÉ EXISTE: Separa el formato PCAPNG de PcapDeepAnalyzer para mantener < 199L (SRP).
library;

import 'dart:convert';
import 'dart:typed_data';

/// Lector tolerante de archivos PCAPNG sin dependencias externas ni root.
abstract final class PcapngReader {
  static const int _blockShb = 0x0a0d0d0a;
  static const int _blockIdb = 0x00000001;
  static const int _blockSpb = 0x00000003;
  static const int _blockEpb = 0x00000006;

  /// Devuelve true si [bytes] comienza con la cabecera mágica PCAPNG (`0a 0d 0d 0a`).
  static bool isPcapng(Uint8List bytes) =>
      bytes.length >= 28 &&
      bytes[0] == 0x0a &&
      bytes[1] == 0x0d &&
      bytes[2] == 0x0d &&
      bytes[3] == 0x0a;

  /// Recorre todos los bloques de [bytes] e invoca [onPacket] por cada paquete válido.
  /// Devuelve `null` si se leyó correctamente o un mensaje de error si el SHB es inválido.
  static String? forEachPacket(
    Uint8List bytes,
    void Function(Uint8List packet, int linkType, String? comment) onPacket,
  ) {
    if (!isPcapng(bytes)) return 'cabecera PCAPNG inválida o truncada';
    final bd = ByteData.sublistView(bytes);
    Endian endian = Endian.little;
    final linkTypes = <int>[];
    var offset = 0;

    while (offset + 12 <= bytes.length) {
      final rawType = bd.getUint32(offset, endian);
      // En un nuevo SHB (simétrico 0x0a0d0d0a) re-evaluamos endianness antes de leer longitud.
      if (rawType == _blockShb) {
        if (offset + 28 > bytes.length) break;
        final leMagic = bd.getUint32(offset + 8, Endian.little);
        final beMagic = bd.getUint32(offset + 8, Endian.big);
        if (leMagic == 0x1a2b3c4d) {
          endian = Endian.little;
        } else if (beMagic == 0x1a2b3c4d) {
          endian = Endian.big;
        } else {
          return 'PCAPNG: byte-order magic inválido';
        }
        linkTypes.clear();
      }

      final blockLen = bd.getUint32(offset + 4, endian);
      if (blockLen < 12 || blockLen % 4 != 0 || offset + blockLen > bytes.length) {
        break;
      }

      final bodyStart = offset + 8;
      final bodyEnd = offset + blockLen - 4;

      if (rawType == _blockIdb && bodyEnd - bodyStart >= 8) {
        linkTypes.add(bd.getUint16(bodyStart, endian));
      } else if (rawType == _blockEpb && bodyEnd - bodyStart >= 20) {
        final ifaceId = bd.getUint32(bodyStart, endian);
        final capLen = bd.getUint32(bodyStart + 12, endian);
        final pktStart = bodyStart + 20;
        if (capLen > 0 && pktStart + capLen <= bodyEnd) {
          final linkType = ifaceId < linkTypes.length ? linkTypes[ifaceId] : 1;
          final padded = (capLen + 3) & ~3;
          final comment = _extractComment(bytes, bd, pktStart + padded, bodyEnd, endian);
          onPacket(Uint8List.sublistView(bytes, pktStart, pktStart + capLen), linkType, comment);
        }
      } else if (rawType == _blockSpb && bodyEnd - bodyStart >= 4) {
        final pktStart = bodyStart + 4;
        final capLen = bodyEnd - pktStart;
        if (capLen > 0) {
          final linkType = linkTypes.isNotEmpty ? linkTypes.first : 1;
          onPacket(Uint8List.sublistView(bytes, pktStart, pktStart + capLen), linkType, null);
        }
      }

      offset += blockLen;
    }
    return null;
  }

  /// Extrae `opt_comment` (código 1) de las opciones de un EPB (ej. metadatos PCAPdroid).
  static String? _extractComment(
    Uint8List bytes,
    ByteData bd,
    int optOffset,
    int bodyEnd,
    Endian endian,
  ) {
    var pos = optOffset;
    while (pos + 4 <= bodyEnd) {
      final code = bd.getUint16(pos, endian);
      final len = bd.getUint16(pos + 2, endian);
      pos += 4;
      if (code == 0) break; // opt_endofopt
      if (pos + len > bodyEnd) break;
      if (code == 1 && len > 0) {
        final raw = utf8.decode(
          Uint8List.sublistView(bytes, pos, pos + len),
          allowMalformed: true,
        ).trim();
        if (raw.isNotEmpty) return raw;
      }
      pos += (len + 3) & ~3;
    }
    return null;
  }
}
