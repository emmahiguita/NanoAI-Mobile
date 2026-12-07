// pcap_analyzer.dart — CLI de escritorio para análisis profundo de pcaps.
// QUÉ HACE: Analiza un .pcap con el motor Dart (siempre) y con tshark (si existe).
// CÓMO: `dart run tool/pcap_analyzer.dart [--json] [--no-tshark] <captura.pcap>`.
// POR QUÉ EXISTE: Da el pack de escritorio sin root y sin depender de tshark.
import 'dart:convert';
import 'dart:io';

import 'package:nanoai/core/services/pcap_deep_analyzer.dart';

Future<void> main(List<String> args) async {
  final files = args.where((arg) => !arg.startsWith('-')).toList();
  final asJson = args.contains('--json');
  final useTshark = !args.contains('--no-tshark');
  if (files.isEmpty) {
    stderr.writeln(
      'Uso: dart run tool/pcap_analyzer.dart [--json] [--no-tshark] <captura.pcap>',
    );
    exit(64);
  }
  final file = File(files.first);
  if (!await file.exists()) {
    stderr.writeln('No existe: ${files.first}');
    exit(66);
  }
  final bytes = await file.readAsBytes();
  final report = PcapDeepAnalyzer.analyzeBytes(bytes);
  if (asJson) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(_toJson(report)));
    return;
  }
  stdout.writeln(report.toText());
  if (report.error == null && useTshark) {
    final extra = await _runTshark(file.path);
    if (extra != null && extra.isNotEmpty) {
      stdout.writeln('\n=== TSHARK (detectado en PATH) ===');
      stdout.writeln(extra);
    }
  }
}

Map<String, dynamic> _toJson(PcapDeepReport report) => {
      'packets': report.packets,
      'bytes': report.bytes,
      'arp': report.arp,
      'tcp': report.tcp,
      'udp': report.udp,
      'icmp': report.icmp,
      'ipv6': report.ipv6,
      'talkers': {for (final e in report.talkers) e.key: e.value},
      'dns': {for (final e in report.dns) e.key: e.value},
      'sni': {for (final e in report.sni) e.key: e.value},
      'http': {for (final e in report.http) e.key: e.value},
      'arpAlerts': report.arpAlerts,
      'error': report.error,
    };

Future<String?> _runTshark(String path) async {
  try {
    if (!await _hasBinary('tshark')) return null;
    final result = await Process.run('tshark', [
      '-r',
      path,
      '-q',
      '-z',
      'io,phs',
      '-z',
      'endpoints,ip',
    ]);
    final output = '${result.stdout}${result.stderr}'.trim();
    if (output.isEmpty) return null;
    return output.length > 64 * 1024 ? output.substring(0, 64 * 1024) : output;
  } catch (_) {
    return null;
  }
}

Future<bool> _hasBinary(String name) async {
  try {
    final probe = Platform.isWindows ? 'where' : 'which';
    final result = await Process.run(probe, [name]);
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}
