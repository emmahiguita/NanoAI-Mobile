import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Perfil de voz clonada/diseñada retornado por `GET /profiles` en OmniVoice.
class OmniVoiceProfile {
  const OmniVoiceProfile({
    required this.id,
    required this.name,
    required this.language,
    required this.kind,
  });

  final String id;
  final String name;
  final String language;
  final String kind;

  factory OmniVoiceProfile.fromJson(Map<String, dynamic> json) => OmniVoiceProfile(
    id: (json['id'] ?? '').toString(),
    name: (json['name'] ?? json['id'] ?? 'Voz').toString(),
    language: (json['language'] ?? 'Auto').toString(),
    kind: (json['kind'] ?? 'clone').toString(),
  );
}

/// Cliente HTTP + WebSocket para el servidor local OmniVoice (`127.0.0.1:3900`).
///
/// QUÉ HACE: lista perfiles clonados (`GET /profiles`) y sintetiza voz en
/// streaming PCM16 @ 24kHz mono vía `ws://<host>/ws/tts`.
/// CÓMO FUNCIONA: envía JSON `{text, voice, language, speed}` y emite chunks
/// binarios al instante conforme el modelo los genera (<200ms TTFA).
/// POR QUÉ: permite hablar con voces clonadas ultraligeras (~690 KB) en tiempo real.
class OmniVoiceClient {
  OmniVoiceClient({
    this.baseUrl = 'http://127.0.0.1:3900',
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;

  /// Consulta los perfiles de voz disponibles en el servidor OmniVoice.
  Future<List<OmniVoiceProfile>> fetchProfiles() async {
    final uri = Uri.parse('$baseUrl/profiles');
    final res = await _http.get(uri).timeout(const Duration(seconds: 4));
    if (res.statusCode != 200) {
      throw HttpException('OmniVoice /profiles status ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(OmniVoiceProfile.fromJson)
        .where((p) => p.id.isNotEmpty)
        .toList();
  }

  /// Abre `ws://<host>/ws/tts` y emite chunks binarios PCM16 @ 24kHz mono.
  Stream<Uint8List> streamSpeak({
    required String text,
    String? profileId,
    String language = 'es',
    double speed = 1.0,
  }) async* {
    final clean = text.trim();
    if (clean.isEmpty) return;

    final parsed = Uri.parse(baseUrl);
    final wsScheme = parsed.scheme == 'https' ? 'wss' : 'ws';
    final wsUri = parsed.replace(scheme: wsScheme, path: '/ws/tts');

    final ws = await WebSocket.connect(wsUri.toString()).timeout(
      const Duration(seconds: 5),
    );
    final controller = StreamController<Uint8List>();
    late final StreamSubscription<dynamic> sub;
    sub = ws.listen(
      (msg) {
        if (msg is List<int>) {
          if (!controller.isClosed) {
            controller.add(msg is Uint8List ? msg : Uint8List.fromList(msg));
          }
          return;
        }
        if (msg is String) {
          try {
            final data = jsonDecode(msg) as Map<String, dynamic>;
            final type = data['type'];
            if (type == 'done') {
              unawaited(controller.close());
            } else if (type == 'error') {
              controller.addError(
                StateError((data['detail'] ?? 'OmniVoice error').toString()),
              );
              unawaited(controller.close());
            }
          } catch (e) {
            debugPrint('[omnivoice] parse msg error: $e');
          }
        }
      },
      onError: (Object e) {
        if (!controller.isClosed) {
          controller.addError(e);
          unawaited(controller.close());
        }
      },
      onDone: () {
        if (!controller.isClosed) unawaited(controller.close());
      },
      cancelOnError: true,
    );

    ws.add(
      jsonEncode({
        'text': clean,
        if (profileId != null && profileId.isNotEmpty) 'voice': profileId,
        'language': language,
        'speed': speed,
      }),
    );

    try {
      await for (final chunk in controller.stream) {
        yield chunk;
      }
    } finally {
      await sub.cancel();
      await ws.close();
      if (!controller.isClosed) await controller.close();
    }
  }

  /// Libera el pool de conexiones HTTP subyacente para evitar fugas de sockets.
  void close() => _http.close();
}
