// pcap_deep_analyzer.dart — Análisis profundo de PCAP clásico y PCAPNG, 100% Dart.
// QUÉ HACE: Resume paquetes, protocolos, top talkers, DNS, SNI TLS, Host HTTP, ARP y
//   comentarios/atribución PCAPNG (p. ej. PCAPdroid dump_extensions).
// CÓMO FUNCIONA: Recorre registros libpcap o bloques PCAPNG (vía PcapngReader), decodifica
//   IPv4/IPv6/TCP/UDP y delega los payloads en pcap_payload_parsers.dart.
// POR QUÉ EXISTE: Da análisis forense portable (Android/escritorio) sin tshark (< 199L).
library;

import 'dart:typed_data';

import 'arp_identity_detector.dart';
import 'pcap_cleartext_detector.dart';
import 'pcap_deep_report.dart';
import 'pcap_payload_parsers.dart';
import 'pcapng_reader.dart';

export 'pcap_deep_report.dart';

/// Estadísticas mutables durante el recorrido del pcap.
class _Stats {
  int arp = 0, tcp = 0, udp = 0, icmp = 0, ipv6 = 0;
  final talkers = <String, int>{};
  final dns = <String, int>{};
  final sni = <String, int>{};
  final http = <String, int>{};
  final comments = <String, int>{};
  final cleartext = <String>{};
  final arpTracker = ArpIdentityTracker();
}

/// Analizador de capturas libpcap clásico (us/ns) y PCAPNG en Dart puro.
abstract final class PcapDeepAnalyzer {
  /// Analiza [bytes] y devuelve el resumen; nunca lanza por datos truncados.
  static PcapDeepReport analyzeBytes(Uint8List bytes) {
    if (bytes.length < 24) return _error('archivo demasiado pequeño');
    final stats = _Stats();
    var packets = 0;
    var total = 0;

    if (PcapngReader.isPcapng(bytes)) {
      final err = PcapngReader.forEachPacket(bytes, (packet, linkType, comment) {
        packets++;
        total += packet.length;
        if (comment != null) _bump(stats.comments, comment);
        _parsePacket(packet, linkType, stats);
      });
      if (err != null) return _error(err);
      return _buildReport(packets, total, stats);
    }

    final bd = ByteData.sublistView(bytes);
    final le = bd.getUint32(0, Endian.little);
    final Endian endian;
    if (le == 0xa1b2c3d4 || le == 0xa1b23c4d) {
      endian = Endian.little;
    } else if (bd.getUint32(0, Endian.big) == 0xa1b2c3d4 ||
        bd.getUint32(0, Endian.big) == 0xa1b23c4d) {
      endian = Endian.big;
    } else {
      return _error('formato no reconocido (se requiere libpcap clásico o PCAPNG)');
    }
    final linkType = bd.getUint32(20, endian);
    var offset = 24;
    while (offset + 16 <= bytes.length) {
      final incl = bd.getUint32(offset + 8, endian);
      offset += 16;
      if (incl == 0 || offset + incl > bytes.length) break;
      final packet = Uint8List.sublistView(bytes, offset, offset + incl);
      packets++;
      total += incl;
      _parsePacket(packet, linkType, stats);
      offset += incl;
    }
    return _buildReport(packets, total, stats);
  }

  static PcapDeepReport _buildReport(int packets, int total, _Stats stats) =>
      PcapDeepReport(
        packets: packets,
        bytes: total,
        arp: stats.arp,
        tcp: stats.tcp,
        udp: stats.udp,
        icmp: stats.icmp,
        ipv6: stats.ipv6,
        talkers: _top(stats.talkers),
        dns: _top(stats.dns),
        sni: _top(stats.sni),
        http: _top(stats.http),
        arpAlerts: stats.arpTracker.alerts.map((a) => a.toString()).toList(),
        cleartextAlerts: stats.cleartext.take(10).toList(),
        appComments: _top(stats.comments),
      );

  static PcapDeepReport _error(String message) => PcapDeepReport(
        packets: 0,
        bytes: 0,
        arp: 0,
        tcp: 0,
        udp: 0,
        icmp: 0,
        ipv6: 0,
        talkers: const [],
        dns: const [],
        sni: const [],
        http: const [],
        arpAlerts: const [],
        error: message,
      );

  static void _parsePacket(Uint8List p, int linkType, _Stats s) {
    var ipOffset = 0;
    if (linkType == 1) {
      if (p.length < 14) return;
      var etherType = (p[12] << 8) | p[13];
      ipOffset = 14;
      if (etherType == 0x8100 && p.length >= 18) {
        etherType = (p[16] << 8) | p[17];
        ipOffset = 18;
      }
      if (etherType == 0x0806) {
        s.arp++;
        s.arpTracker.observeEthernet(p);
        return;
      }
    } else if (linkType != 101) {
      return;
    }
    if (ipOffset >= p.length) return;
    final version = p[ipOffset] >> 4;
    if (version == 4) {
      final ihl = (p[ipOffset] & 0x0f) * 4;
      if (ihl < 20 || ipOffset + ihl > p.length) return;
      final src = '${p[ipOffset + 12]}.${p[ipOffset + 13]}.'
          '${p[ipOffset + 14]}.${p[ipOffset + 15]}';
      _bump(s.talkers, src);
      _transport(p, ipOffset + ihl, p[ipOffset + 9], s);
    } else if (version == 6) {
      s.ipv6++;
      if (ipOffset + 40 > p.length) return;
      _bump(s.talkers, _ipv6(p, ipOffset + 8));
      _transport(p, ipOffset + 40, p[ipOffset + 6], s);
    }
  }

  static void _transport(Uint8List p, int offset, int proto, _Stats s) {
    if (proto == 1) {
      s.icmp++;
      return;
    }
    if (proto != 6 && proto != 17) return;
    if (offset + 4 > p.length) return;
    final srcPort = (p[offset] << 8) | p[offset + 1];
    final dstPort = (p[offset + 2] << 8) | p[offset + 3];
    final int payload;
    if (proto == 6) {
      if (offset + 20 > p.length) return;
      final dataOffset = (p[offset + 12] >> 4) * 4;
      if (dataOffset < 20) return;
      payload = offset + dataOffset;
      s.tcp++;
    } else {
      payload = offset + 8;
      s.udp++;
    }
    if (payload > p.length) return;
    final body = Uint8List.sublistView(p, payload);
    if (proto == 17 && (srcPort == 53 || dstPort == 53)) {
      final name = dnsQueryName(body);
      if (name != null) _bump(s.dns, name);
    } else if (proto == 6 && dstPort == 443) {
      final name = tlsSni(body);
      if (name != null) _bump(s.sni, name);
    } else if (proto == 6 && dstPort == 80) {
      final host = httpHost(body);
      if (host != null) _bump(s.http, host);
    }
    if (proto == 6 && s.cleartext.length < 10) {
      final leak = PcapCleartextDetector.inspectTcpPayload(body, dstPort);
      if (leak != null) s.cleartext.add(leak);
    }
  }

  static String _ipv6(Uint8List p, int offset) {
    final parts = <String>[];
    for (var i = 0; i < 16; i += 2) {
      parts.add(((p[offset + i] << 8) | p[offset + i + 1]).toRadixString(16));
    }
    return parts.join(':');
  }

  static void _bump(Map<String, int> map, String key) {
    map[key] = (map[key] ?? 0) + 1;
  }

  static List<MapEntry<String, int>> _top(Map<String, int> map) {
    final list = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list.take(10).toList();
  }
}
