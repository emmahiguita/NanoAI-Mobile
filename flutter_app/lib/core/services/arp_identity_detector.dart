// arp_identity_detector.dart — Detección de cambios de identidad ARP en capturas.
// QUÉ HACE: Rastrea IP→MAC observadas en ARP IPv4 y marca cambios de MAC.
// CÓMO FUNCIONA: Parsea el frame Ethernet (con VLAN) y el encabezado ARP de 28 bytes.
// POR QUÉ EXISTE: Es un indicador defensivo de posible spoofing, no una prueba.
library;

import 'dart:typed_data';

/// Cambio observado de MAC para una IP.
class ArpIdentityAlert {
  final String ip;
  final String previousMac;
  final String currentMac;

  const ArpIdentityAlert(this.ip, this.previousMac, this.currentMac);

  @override
  String toString() => '$ip cambió $previousMac → $currentMac';
}

/// Rastrea identidades ARP (IP→MAC) y acumula cambios.
class ArpIdentityTracker {
  final _seen = <String, String>{};
  final alerts = <ArpIdentityAlert>[];

  /// Observa un frame Ethernet; solo procesa ARP IPv4 (EtherType 0x0806).
  void observeEthernet(Uint8List frame) {
    if (frame.length < 14) return;
    var offset = 14;
    var etherType = (frame[12] << 8) | frame[13];
    if (etherType == 0x8100 && frame.length >= 18) {
      etherType = (frame[16] << 8) | frame[17];
      offset = 18;
    }
    if (etherType != 0x0806 || frame.length < offset + 28) return;
    final htype = (frame[offset] << 8) | frame[offset + 1];
    final ptype = (frame[offset + 2] << 8) | frame[offset + 3];
    if (htype != 1 || ptype != 0x0800) return;
    if (frame[offset + 4] != 6 || frame[offset + 5] != 4) return;
    final mac = _mac(frame, offset + 8);
    final ip = _ipv4(frame, offset + 14);
    // Ignora sondas ARP (MAC/IP cero) para no generar falsos positivos.
    if (mac == '00:00:00:00:00:00' || ip == '0.0.0.0') return;
    final previous = _seen[ip];
    if (previous != null && previous != mac) {
      alerts.add(ArpIdentityAlert(ip, previous, mac));
    }
    _seen[ip] = mac;
  }

  static String _mac(Uint8List b, int o) => List.generate(
        6,
        (i) => b[o + i].toRadixString(16).padLeft(2, '0'),
      ).join(':');

  static String _ipv4(Uint8List b, int o) =>
      '${b[o]}.${b[o + 1]}.${b[o + 2]}.${b[o + 3]}';
}
