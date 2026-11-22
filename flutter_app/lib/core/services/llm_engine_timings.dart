import 'dart:convert';

/// Utilidades compartidas para construir payloads `/completion` y extraer
/// métricas reales (`tps`, `prefill_ms`, `decode_ms`) de la respuesta del motor.
///
/// Evita duplicar la extracción de `timings` entre el modo síncrono y el modo SSE.

/// Extrae el mapa `timings` si está presente y es un objeto JSON válido.
Map<String, dynamic>? extractTimingsMap(Map<String, dynamic> payload) {
  final timings = payload['timings'];
  return timings is Map<String, dynamic> ? timings : null;
}

/// Calcula tokens/segundo reales reportados por `llama.cpp` sin inventar valores.
double? extractTpsFromTimings(Map<String, dynamic>? timings) {
  if (timings == null) return null;
  final perSecond = timings['predicted_per_second'];
  if (perSecond is num && perSecond > 0) return perSecond.toDouble();
  final perTokenMs = timings['predicted_per_token_ms'];
  if (perTokenMs is num && perTokenMs > 0) return 1000.0 / perTokenMs.toDouble();
  return null;
}

/// Extrae un entero de `timings` probando una lista ordenada de claves candidatas.
int extractTimingInt(Map<String, dynamic>? timings, List<String> keys) {
  if (timings == null) return 0;
  for (final key in keys) {
    final value = timings[key];
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value) ?? 0;
  }
  return 0;
}

/// Serializa el cuerpo JSON para `POST /completion` (tanto stream como no-stream).
String buildCompletionPayload({
  required String prompt,
  required int maxTokens,
  required double temperature,
  required bool stream,
  double? topP,
  List<String>? stopTokens,
  String? requestId,
  String? sessionId,
  String? context,
  List<Map<String, String>>? history,
}) {
  return jsonEncode({
    'prompt': prompt,
    'n_predict': maxTokens,
    'temperature': temperature,
    if (topP != null) 'top_p': topP,
    'repeat_penalty': 1.1,
    if (stopTokens != null) 'stop': stopTokens,
    'stream': stream,
    if (requestId != null && requestId.isNotEmpty) 'request_id': requestId,
    if (sessionId != null && sessionId.isNotEmpty) 'session_id': sessionId,
    if (context != null && context.isNotEmpty) 'context': context,
    if (history != null && history.isNotEmpty) 'history': history,
  });
}
