// ssdp_discovery.dart — Descubrimiento SSDP/UPnP en la LAN, sin root.
// QUÉ HACE: Envía M-SEARCH y recopila respuestas (router, TV, IoT, impresoras).
// CÓMO FUNCIONA: RawDatagramSocket a 239.255.255.250:1900 con timeout acotado.
// POR QUÉ EXISTE: Inventario LAN real sin capturar tráfico ni privilegios (< 199L).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Dispositivo que respondió a SSDP.
class SsdpDevice {
  final String location;
  final String server;
  final String st;
  final String usn;

  const SsdpDevice({
    required this.location,
    required this.server,
    required this.st,
    required this.usn,
  });
}

/// Descubrimiento SSDP/UPnP de la red local.
abstract final class SsdpDiscovery {
  static const _group = '239.255.255.250';
  static const _port = 1900;

  /// Envía M-SEARCH y devuelve los dispositivos únicos que respondan.
  static Future<List<SsdpDevice>> discover({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final RawDatagramSocket socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    } catch (_) {
      return const [];
    }
    try {
      socket.broadcastEnabled = true;
    } catch (_) {
      // Algunos sistemas restringen multicast; se intenta igual.
    }
    final devices = <String, SsdpDevice>{};
    final done = Completer<void>();
    final subscription = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram == null) return;
      final text = latin1.decode(datagram.data, allowInvalid: true);
      if (!text.startsWith('HTTP/1.1 200') && !text.startsWith('NOTIFY')) {
        return;
      }
      final headers = _headers(text);
      final location = headers['location'] ?? '';
      final usn = headers['usn'] ?? location;
      if (location.isEmpty && usn.isEmpty) return;
      devices[usn] = SsdpDevice(
        location: location,
        server: headers['server'] ?? '',
        st: headers['st'] ?? '',
        usn: usn,
      );
    });
    final message = utf8.encode(
      'M-SEARCH * HTTP/1.1\r\n'
      'HOST: $_group:$_port\r\n'
      'MAN: "ssdp:discover"\r\n'
      'MX: 2\r\n'
      'ST: ssdp:all\r\n\r\n',
    );
    final target = InternetAddress(_group);
    try {
      for (var i = 0; i < 3; i++) {
        socket.send(message, target, _port);
      }
    } catch (_) {
      if (!done.isCompleted) done.complete();
    }
    Timer(timeout, () {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    await subscription.cancel();
    socket.close();
    return devices.values.toList();
  }

  static Map<String, String> _headers(String text) {
    final out = <String, String>{};
    for (final line in text.split('\r\n')) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      out[line.substring(0, index).toLowerCase()] =
          line.substring(index + 1).trim();
    }
    return out;
  }
}
