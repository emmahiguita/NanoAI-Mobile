part of 'nano_cloud_stt_client.dart';

/// Señal privada de fallo de red: permite abortar la cadena cloud completa (V24) y
/// caer directo a whisper local en vez de esperar ~40s entre proveedores sin conexión.
class _CloudSttNetworkError implements Exception {
  const _CloudSttNetworkError();
}

/// Adaptadores HTTP de transporte WAV hacia endpoints Whisper compatibles y Gemini Audio.
///
/// QUÉ HACE:
/// Ejecuta las peticiones multipart (`/audio/transcriptions`) y JSON (`:generateContent`)
/// cerrando siempre `http.Client` de forma determinista en bloques `finally`.
///
/// POR QUÉ EXISTE:
/// Separa el transporte de red del orquestador de credenciales (`< 120` líneas, SRP).
extension _NanoCloudSttHttp on NanoCloudSttClient {
  Future<String?> _postOpenAiWhisperMultipart({
    required String baseUrl,
    required String apiKey,
    required String model,
    required Uint8List wavBytes,
    required String language,
    required List<String> hints,
  }) async {
    final client = http.Client();
    try {
      final cleanBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
      final uri = Uri.parse('$cleanBase/audio/transcriptions');
      final req = http.MultipartRequest('POST', uri)
        ..headers['Authorization'] = 'Bearer $apiKey'
        ..fields['model'] = model
        ..fields['language'] = language
        ..fields['temperature'] = '0'
        ..fields['response_format'] = 'json';
      if (hints.isNotEmpty) {
        req.fields['prompt'] = hints.take(25).join(', ');
      }
      req.files.add(
        http.MultipartFile.fromBytes(
          'file',
          wavBytes,
          filename: 'utterance.wav',
        ),
      );
      final streamed = await client.send(req).timeout(const Duration(seconds: 14));
      final body = await streamed.stream.bytesToString().timeout(const Duration(seconds: 10));
      if (streamed.statusCode != 200) return null;
      final decoded = jsonDecode(body);
      final text = (decoded is Map ? '${decoded['text'] ?? ''}' : '').trim();
      return text.isEmpty ? '' : text;
    } on TimeoutException {
      throw const _CloudSttNetworkError();
    } on http.ClientException {
      throw const _CloudSttNetworkError();
    } catch (e) {
      debugPrint('[cloud_stt] $model fallback: $e');
      return null;
    } finally {
      client.close();
    }
  }

  Future<String?> _postGeminiAudioWav({
    required String baseUrl,
    required String apiKey,
    required String configuredModel,
    required Uint8List wavBytes,
    required List<String> hints,
  }) async {
    final client = http.Client();
    try {
      final encoded = await Isolate.run(() => base64Encode(wavBytes));
      final cleanBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
      final vocab = hints.isEmpty ? '' : ' Vocabulario frecuente: ${hints.take(20).join(", ")}.';
      final modelsToTry = <String>{
        if (configuredModel.isNotEmpty && !configuredModel.contains('3.8')) configuredModel,
        'gemini-2.5-flash',
        'gemini-2.0-flash',
      };
      for (final model in modelsToTry) {
        final res = await client
            .post(
              Uri.parse('$cleanBase/models/${Uri.encodeComponent(model)}:generateContent'),
              headers: {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'inlineData': {'mimeType': 'audio/wav', 'data': encoded}},
                      {
                        'text':
                            'Transcribe literalmente palabra por palabra el audio en español con puntuación profesional '
                            '(¿?, ¡!, comas y puntos). No respondas la pregunta, no resumas ni agregues explicaciones. '
                            'Si solo hay silencio o ruido sin voz humana, devuelve exactamente cadena vacía.$vocab',
                      },
                    ],
                  },
                ],
                'generationConfig': {'temperature': 0.0, 'maxOutputTokens': 1024},
              }),
            )
            .timeout(const Duration(seconds: 14));
        if (res.statusCode != 200) continue;
        final raw = jsonDecode(res.body);
        final parts = (((raw is Map ? raw['candidates'] : null) as List?)?.firstOrNull as Map?)?['content']?['parts'];
        if (parts is! List) continue;
        final text = parts
            .whereType<Map>()
            .where((p) => p['thought'] != true)
            .map((p) => '${p['text'] ?? ''}')
            .join()
            .trim();
        return text;
      }
      return null;
    } on TimeoutException {
      throw const _CloudSttNetworkError();
    } on http.ClientException {
      throw const _CloudSttNetworkError();
    } catch (e) {
      debugPrint('[cloud_stt] gemini fallback: $e');
      return null;
    } finally {
      client.close();
    }
  }
}
