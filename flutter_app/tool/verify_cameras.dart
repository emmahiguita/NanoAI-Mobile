// Auditoría de cámaras públicas: comprueba qué fuentes responden de verdad.
// Uso: dart run tool/verify_cameras.dart [fuente] [cantidad]
//   fuente: digitraffic | hk | alertca | wsdot | tfl
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:nanoai/core/services/weather/camera_feed_verifier.dart';

const _ua = {'User-Agent': 'NanoAI-Mobile/1.0 (camera audit)', 'Accept': '*/*'};

Future<List<String>> _digitraffic(http.Client client, int limit) async {
  final resp = await client
      .get(Uri.parse('https://tie.digitraffic.fi/api/weathercam/v1/stations'), headers: _ua)
      .timeout(const Duration(seconds: 20));
  final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List;
  final urls = <String>[];
  for (final raw in feats) {
    final presets = ((raw as Map)['properties'] as Map)['presets'] as List? ?? const [];
    for (final preset in presets.whereType<Map>()) {
      final id = '${preset['id']}';
      if (preset['inCollection'] == true && RegExp(r'^C\d+$').hasMatch(id)) {
        urls.add('https://weathercam.digitraffic.fi/$id.jpg');
        break;
      }
    }
    if (urls.length >= limit) break;
  }
  return urls;
}

Future<List<String>> _hk(http.Client client, int limit) async {
  final resp = await client.get(
    Uri.parse('https://data.gov.hk/en-data/api/3/action/package_show?id=hk-td-tis_2-traffic-snapshot-images'),
    headers: _ua,
  ).timeout(const Duration(seconds: 25));
  final resources = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['result']['resources'] as List;
  return [
    for (final raw in resources.take(limit))
      if ('${(raw as Map)['url']}'.endsWith('.JPG')) '${raw['url']}',
  ];
}

Future<List<String>> _alertCa(http.Client client, int limit) async {
  final resp = await client.get(
    Uri.parse('https://cameras.alertcalifornia.org/public-camera-data/all_cameras-v3.json'),
    headers: _ua,
  ).timeout(const Duration(seconds: 20));
  final feats = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['features'] as List;
  return [
    for (final raw in feats.take(limit))
      'https://cameras.alertcalifornia.org/public-camera-data/${((raw as Map)['properties'] as Map)['id']}/latest-frame.jpg',
  ];
}

Future<List<String>> _wsdot(http.Client client, int limit) async {
  final resp = await client.get(
    Uri.parse('https://data.wsdot.wa.gov/travelcenter/Cameras.json'),
    headers: _ua,
  ).timeout(const Duration(seconds: 20));
  final feats = (jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true)) as Map)['features'] as List;
  return [
    for (final raw in feats.take(limit))
      if ('${((raw as Map)['attributes'] as Map)['ImageURL']}'.startsWith('http'))
        '${raw['attributes']['ImageURL']}',
  ];
}

Future<List<String>> _tfl(http.Client client, int limit) async {
  final resp = await client.get(
    Uri.parse('https://api.tfl.gov.uk/Place/Type/JamCam'),
    headers: {'User-Agent': _ua['User-Agent']!, 'Accept': 'application/json'},
  ).timeout(const Duration(seconds: 20));
  final urls = <String>[];
  for (final raw in jsonDecode(utf8.decode(resp.bodyBytes)) as List) {
    for (final prop in ((raw as Map)['additionalProperties'] as List? ?? const [])) {
      if ((prop as Map)['key'] == 'imageUrl' && '${prop['value']}'.startsWith('https://')) {
        urls.add('${prop['value']}');
      }
    }
    if (urls.length >= limit) break;
  }
  return urls;
}

Future<void> main(List<String> args) async {
  final source = args.isEmpty ? 'digitraffic' : args.first;
  final limit = int.tryParse(args.length > 1 ? args[1] : '') ?? 100;
  final client = http.Client();
  List<String> urls;
  try {
    urls = source.startsWith('http')
        ? [source]
        : switch (source) {
            'hk' => await _hk(client, limit),
            'alertca' => await _alertCa(client, limit),
            'wsdot' => await _wsdot(client, limit),
            'tfl' => await _tfl(client, limit),
            _ => await _digitraffic(client, limit),
          };
  } finally {
    client.close();
  }
  if (urls.isEmpty) {
    stdout.writeln('Sin URLs para $source');
    exit(1);
  }
  stdout.writeln('[$source] verificando ${urls.length} cámaras…');
  final results = await CameraFeedVerifier.checkAll(
    urls,
    concurrency: 8,
    budget: const Duration(seconds: 6),
  );
  final counts = <String, int>{};
  var latency = 0;
  for (final result in results.values) {
    counts[result.status.name] = (counts[result.status.name] ?? 0) + 1;
    latency += result.latency?.inMilliseconds ?? 0;
  }
  final ok = (counts['liveImage'] ?? 0) + (counts['liveVideo'] ?? 0);
  stdout.writeln(
      'OK=$ok/${results.length} latencia media=${(latency / results.length).round()} ms');
  for (final entry in counts.entries) {
    stdout.writeln('  ${entry.key}: ${entry.value}');
  }
  final problems = results.entries.where((e) => e.value.status != CameraFeedStatus.liveImage);
  for (final entry in problems.take(6)) {
    stdout.writeln('  ${entry.value.status.name}: ${entry.key} → ${entry.value.detail}');
  }
}
