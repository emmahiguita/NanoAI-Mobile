import 'dart:convert';

/// Valida readiness real del runtime: HTTP 200 y `state == "MODEL_READY"`.
/// `/health` es solo liveness (el socket vive antes de cargar el GGUF).
bool engineReadinessIsReady({required int statusCode, required String body}) {
  if (statusCode != 200) return false;
  try {
    final payload = jsonDecode(body);
    return payload is Map && payload['state'] == 'MODEL_READY';
  } on FormatException {
    return false;
  }
}

/// Valida liveness del runtime para no marcar como disponible un servicio ajeno.
/// Exige HTTP 200 y JSON `{ "status": "ok" }`, como publica nanortime.
bool engineLivenessIsHealthy({required int statusCode, required String body}) {
  if (statusCode != 200) return false;
  try {
    final payload = jsonDecode(body);
    return payload is Map && payload['status'] == 'ok';
  } on FormatException {
    return false;
  }
}
