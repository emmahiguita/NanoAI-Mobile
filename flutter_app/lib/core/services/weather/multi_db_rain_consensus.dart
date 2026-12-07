// multi_db_rain_consensus.dart — Consenso meteorológico multi-base de datos sin LLM.
// QUÉ HACE: Consulta en paralelo múltiples modelos numéricos globales (ECMWF IFS, NOAA GFS,
//           DWD ICON en Open-Meteo y MET Norway Locationforecast 2.0) para cruzar pronósticos.
// CÓMO FUNCIONA: Calcula el acuerdo entre modelos sobre precipitación >= 0.2 mm en las próximas
//                3 horas, asignando confianza determinista (ALTA/MEDIA/BAJA) y desglose exacto.
// POR QUÉ EXISTE: Responde con datos reales cruzados de varias bases de datos sin usar un LLM (< 130 líneas).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// Resultado consolidado del consenso de precipitación a 3 horas entre 4 modelos meteorológicos.
class MultiDbRainConsensus {
  const MultiDbRainConsensus({
    required this.agreeingRainModels,
    required this.totalModels,
    required this.confidence,
    required this.maxExpectedMm,
    required this.modelBreakdown,
    required this.summary,
  });

  final int agreeingRainModels;
  final int totalModels;
  final String confidence;
  final double maxExpectedMm;
  final List<String> modelBreakdown;
  final String summary;

  Map<String, dynamic> toJson() => {
    'agreeingRainModels': agreeingRainModels,
    'totalModels': totalModels,
    'confidence': confidence,
    'maxExpectedMm': maxExpectedMm,
    'modelBreakdown': modelBreakdown,
    'summary': summary,
  };
}

/// Cliente multi-base para validar pronóstico de lluvia entre ECMWF, GFS, ICON y MET Norway.
abstract final class MultiDbRainConsensusClient {
  static Future<MultiDbRainConsensus?> fetch(
    http.Client client, {
    required double lat,
    required double lon,
  }) async {
    final omUrl = 'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(4)}&longitude=${lon.toStringAsFixed(4)}'
        '&hourly=precipitation&models=ecmwf_ifs025,gfs_seamless,icon_seamless'
        '&forecast_hours=3&timezone=auto';
    final metUrl = 'https://api.met.no/weatherapi/locationforecast/2.0/compact'
        '?lat=${lat.toStringAsFixed(4)}&lon=${lon.toStringAsFixed(4)}';

    final res = await Future.wait<Map<String, dynamic>?>([
      _getJson(client, omUrl),
      _getJson(client, metUrl, headers: const {'User-Agent': 'NanoAI-Mobile/1.0 (https://nanoai.dev)'}),
    ]);

    final entries = <(String, double)>[];
    final hourly = res[0]?['hourly'] as Map<String, dynamic>?;
    if (hourly != null) {
      for (final pair in const [
        ('ECMWF', 'precipitation_ecmwf_ifs025'),
        ('GFS', 'precipitation_gfs_seamless'),
        ('ICON', 'precipitation_icon_seamless'),
      ]) {
        final vals = hourly[pair.$2] as List<dynamic>?;
        if (vals != null && vals.isNotEmpty) {
          final peak = vals.take(3).fold<double>(0.0, (m, v) => math.max(m, (v as num?)?.toDouble() ?? 0.0));
          entries.add((pair.$1, peak));
        }
      }
    }

    final series = (res[1]?['properties'] as Map<String, dynamic>?)?['timeseries'] as List<dynamic>?;
    if (series != null && series.isNotEmpty) {
      var peak = 0.0;
      var found = false;
      for (final item in series.take(3)) {
        final next1h = ((item as Map<String, dynamic>?)?['data'] as Map<String, dynamic>?)?['next_1_hours'] as Map<String, dynamic>?;
        final amt = (next1h?['details'] as Map<String, dynamic>?)?['precipitation_amount'] as num?;
        if (amt != null) {
          found = true;
          peak = math.max(peak, amt.toDouble());
        }
      }
      if (found) entries.add(('MET Norway', peak));
    }

    if (entries.isEmpty) return null;
    final total = entries.length;
    final agreeing = entries.where((e) => e.$2 >= 0.2).length;
    final maxMm = entries.fold<double>(0.0, (m, e) => math.max(m, e.$2));
    final confidence = (agreeing >= 3 || (agreeing == 0 && total >= 3))
        ? 'ALTA'
        : (agreeing == 2 ? 'MEDIA' : 'BAJA');
    final breakdown = [for (final e in entries) '${e.$1} ${e.$2.toStringAsFixed(1)} mm'];
    final verdict = agreeing >= 2
        ? 'lluvia probable ($confidence)'
        : (agreeing == 1 ? 'probabilidad aislada ($confidence)' : 'sin lluvia significativa ($confidence)');
    final summary = 'Consenso multi-base ($agreeing/$total modelos): $verdict · ${breakdown.join(', ')}';

    return MultiDbRainConsensus(
      agreeingRainModels: agreeing,
      totalModels: total,
      confidence: confidence,
      maxExpectedMm: maxMm,
      modelBreakdown: breakdown,
      summary: summary,
    );
  }

  static Future<Map<String, dynamic>?> _getJson(
    http.Client client,
    String url, {
    Map<String, String> headers = const {},
  }) async {
    try {
      final resp = await client.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } on Object {
      return null;
    }
  }
}
