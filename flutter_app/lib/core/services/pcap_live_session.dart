// pcap_live_session.dart — Modelos de estado de una captura PCAPdroid en vivo.
// QUÉ HACE: Describe el resultado de start/stop y la sesión UDP activa.
// POR QUÉ EXISTE: Separa los modelos del controlador para respetar el límite de 199L.
library;

import 'dart:io';
import 'dart:typed_data';

/// Resultado de iniciar o detener una captura en vivo.
class PcapLiveResult {
  final String path;
  final int bytes;
  final int packets;
  final Duration elapsed;
  final String message;

  const PcapLiveResult({
    required this.path,
    required this.bytes,
    required this.packets,
    required this.elapsed,
    required this.message,
  });
}

/// Sesión UDP activa: socket loopback, sink pcap y contadores de recepción.
class PcapLiveSession {
  final String path;
  final int port;
  final RawDatagramSocket socket;
  final IOSink sink;
  final DateTime startedAt;
  int bytes = 0;
  int packets = 0;
  bool running = true;
  bool truncated = false;
  int discarded = 0;
  int? _senderPort;
  int _snaplen = 0;

  /// Crea la sesión; `running` pasa a false al cerrarla.
  PcapLiveSession(this.path, this.port, this.socket, this.sink, this.startedAt);

  /// Guarda el preámbulo PCAP clásico y después cada registro intacto del mismo
  /// emisor local. El límite coincide con el del inspector forense del móvil.
  void receive(Datagram datagram) {
    final raw = datagram.data;
    if (!datagram.address.isLoopback || truncated) return;
    final view = ByteData.sublistView(raw);
    if (_senderPort == null) {
      if (raw.length != 24 ||
          view.getUint32(0, Endian.little) != 0xa1b2c3d4 ||
          view.getUint16(4, Endian.little) != 2 ||
          view.getUint16(6, Endian.little) != 4 ||
          view.getUint32(16, Endian.little) == 0) {
        discarded++;
        return;
      }
      _senderPort = datagram.port;
      _snaplen = view.getUint32(16, Endian.little);
    } else {
      if (datagram.port != _senderPort) return;
      final captured = raw.length - 16;
      if (captured <= 0 ||
          captured > _snaplen ||
          view.getUint32(8, Endian.little) != captured ||
          view.getUint32(12, Endian.little) < captured) {
        discarded++;
        return;
      }
      if (bytes + raw.length > 64 * 1024 * 1024) {
        truncated = true;
        return;
      }
      packets++;
    }
    sink.add(raw);
    bytes += raw.length;
  }

  /// Tiempo transcurrido desde el inicio de la captura.
  Duration get elapsed => DateTime.now().difference(startedAt);
}
