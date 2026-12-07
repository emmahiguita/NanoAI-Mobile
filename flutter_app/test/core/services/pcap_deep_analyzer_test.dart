import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/pcap_deep_analyzer.dart';

void main() {
  test('resume DNS y detecta cambio de MAC ARP', () {
    final report = PcapDeepAnalyzer.analyzeBytes(_buildPcap());
    expect(report.error, isNull);
    expect(report.packets, 3);
    expect(report.arp, 2);
    expect(report.udp, 1);
    expect(report.dns.first.key, 'example.com');
    expect(report.arpAlerts, hasLength(1));
    expect(report.arpAlerts.first, contains('192.168.1.10'));
  });

  test('rechaza un pcap demasiado corto', () {
    final report = PcapDeepAnalyzer.analyzeBytes(Uint8List.fromList([1, 2, 3]));
    expect(report.error, isNotNull);
  });
}

Uint8List _buildPcap() {
  final b = BytesBuilder();
  _u32(b, 0xa1b2c3d4);
  _u16(b, 2);
  _u16(b, 4);
  _u32(b, 0);
  _u32(b, 0);
  _u32(b, 65535);
  _u32(b, 1);
  _record(b, 1, _dnsFrame());
  _record(b, 2, _arpFrame(_mac(0xAA)));
  _record(b, 3, _arpFrame(_mac(0xBB)));
  return b.toBytes();
}

List<int> _dnsFrame() {
  final dns = BytesBuilder();
  _be16(dns, 0x1234);
  _be16(dns, 0x0100);
  _be16(dns, 1);
  _be16(dns, 0);
  _be16(dns, 0);
  _be16(dns, 0);
  dns.add([7, ...'example'.codeUnits, 3, ...'com'.codeUnits, 0]);
  _be16(dns, 1);
  _be16(dns, 1);
  final dnsBytes = dns.toBytes();
  final ip = BytesBuilder();
  ip.add([0x45, 0x00]);
  _be16(ip, 20 + 8 + dnsBytes.length);
  _be16(ip, 0);
  _be16(ip, 0);
  ip.add([64, 17]);
  _be16(ip, 0);
  ip.add([192, 168, 1, 5]);
  ip.add([8, 8, 8, 8]);
  final udp = BytesBuilder();
  _be16(udp, 5353);
  _be16(udp, 53);
  _be16(udp, 8 + dnsBytes.length);
  _be16(udp, 0);
  return [
    ..._mac(0x11),
    ..._mac(0x22),
    0x08,
    0x00,
    ...ip.toBytes(),
    ...udp.toBytes(),
    ...dnsBytes,
  ];
}

List<int> _arpFrame(List<int> mac) => [
      ...List.filled(6, 0xFF),
      ...mac,
      0x08,
      0x06,
      0x00,
      0x01,
      0x08,
      0x00,
      0x06,
      0x04,
      0x00,
      0x01,
      ...mac,
      192,
      168,
      1,
      10,
      0,
      0,
      0,
      0,
      0,
      0,
      192,
      168,
      1,
      1,
    ];

List<int> _mac(int value) => List.filled(6, value);

void _record(BytesBuilder b, int sec, List<int> frame) {
  _u32(b, sec);
  _u32(b, 0);
  _u32(b, frame.length);
  _u32(b, frame.length);
  b.add(frame);
}

void _u16(BytesBuilder b, int v) => b.add([v & 0xff, (v >> 8) & 0xff]);

void _u32(BytesBuilder b, int v) =>
    b.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);

void _be16(BytesBuilder b, int v) => b.add([(v >> 8) & 0xff, v & 0xff]);
