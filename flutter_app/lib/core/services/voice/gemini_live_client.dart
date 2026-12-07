import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'gemini_live_events.dart';
import 'gemini_live_setup_payload.dart';

export 'gemini_live_events.dart';

/// Cliente WebSocket bidireccional para Gemini Multimodal Live (`BidiGenerateContent`).
///
/// QUÉ HACE: transmite PCM 16kHz y frames JPEG de pantalla en tiempo real, recibe audio
/// PCM 24kHz nativo y soporta `sessionResumption` + compresión de contexto.
///
/// CÓMO FUNCIONA: WebSocket persistente con VAD automático, barge-in y cola de envío
/// acotada (descarta frames cuando la red va lenta). POR QUÉ: sobrevive cambios de red
/// y sesiones > 10 min sin crecimiento ilimitado de memoria (< 199 líneas).
class GeminiLiveClient {
  GeminiLiveClient({
    required this.apiKey,
    // Alias rodante del modelo native-audio actual (auditoría V03: el snapshot
    // preview-12-2025 queda descomisionado; este alias sigue al modelo vigente).
    this.model = 'models/gemini-2.5-flash-native-audio-latest',
    this.voiceName = 'Aoede',
    this.systemInstruction,
    this.enableDeviceTools = true,
  });

  final String apiKey;
  final String model;
  final String voiceName;
  final String? systemInstruction;
  final bool enableDeviceTools;

  final _events = StreamController<GeminiLiveEvent>.broadcast();
  WebSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  bool _closed = false;

  // Backpressure de envío (auditoría V15): sin `bufferedAmount` en Dart, se acota el
  // número de chunks PCM "en vuelo" y se drena a ritmo real (~20ms por chunk).
  int _inflightPcm = 0;
  Timer? _drainTimer;
  static const int _maxInflightPcm = 25; // ~500 ms de audio en cola como máximo

  Stream<GeminiLiveEvent> get events => _events.stream;
  bool get isConnected => _socket != null && !_closed;

  /// Abre (o reabre tras reconexión) el WebSocket, opcionalmente reanudando [resumptionHandle].
  Future<bool> connect({String? resumptionHandle}) async {
    if (_closed || apiKey.trim().isEmpty) return false;
    await disconnectSocketOnly();
    final uri = Uri.parse(
      'wss://generativelanguage.googleapis.com/ws/'
      'google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent'
      '?key=${apiKey.trim()}',
    );
    try {
      final ws = await WebSocket.connect(uri.toString()).timeout(
        const Duration(seconds: 12),
      );
      if (_closed) {
        await ws.close();
        return false;
      }
      _socket = ws;
      _drainTimer ??= Timer.periodic(const Duration(milliseconds: 200), (_) {
        // Asume drenaje en tiempo real: 200ms ≈ 10 chunks de 20ms.
        _inflightPcm = _inflightPcm > 10 ? _inflightPcm - 10 : 0;
      });
      _sub = ws.listen(
        _handleMessage,
        onError: (Object err) => _emit(GeminiLiveError(_sanitizeError(err))),
        onDone: () {
          if (!_closed && identical(_socket, ws)) {
            _socket = null;
            _emit(const GeminiLiveError('Conexión de voz cerrada.'));
          }
        },
        cancelOnError: false,
      );
      _sendJson(
        buildGeminiLiveSetupPayload(
          model: model,
          voiceName: voiceName,
          enableDeviceTools: enableDeviceTools,
          systemInstruction: systemInstruction,
          resumptionHandle: resumptionHandle,
        ),
      );
      return true;
    } catch (e) {
      _emit(GeminiLiveError('No se pudo conectar al stream de voz: ${_sanitizeError(e)}'));
      return false;
    }
  }

  /// Elimina credenciales en query string (`key=...`) antes de exponer errores a la UI o logs.
  String _sanitizeError(Object error) =>
      error.toString().replaceAll(RegExp(r'([?&])key=[^&\s\)]+'), r'$1key=***');

  void sendPcmChunk(Uint8List pcm16k) {
    final ws = _socket;
    if (_closed || ws == null || pcm16k.isEmpty) return;
    if (_inflightPcm >= _maxInflightPcm) return; // V15: descarta el frame antes que acumular latencia
    _inflightPcm++;
    _sendJson({
      'realtimeInput': {
        'mediaChunks': [
          {'mimeType': 'audio/pcm;rate=16000', 'data': base64Encode(pcm16k)},
        ],
      },
    });
  }

  /// Envía un frame JPEG liviano de pantalla al stream multimodal de Gemini Live.
  void sendImageFrame(Uint8List jpegBytes) {
    final ws = _socket;
    if (_closed || ws == null || jpegBytes.isEmpty) return;
    _sendJson({
      'realtimeInput': {
        'mediaChunks': [
          {'mimeType': 'image/jpeg', 'data': base64Encode(jpegBytes)},
        ],
      },
    });
  }

  void sendTextPrompt(String text) {
    final ws = _socket;
    if (_closed || ws == null || text.trim().isEmpty) return;
    _sendJson({
      'clientContent': {
        'turns': [
          {'role': 'user', 'parts': [{'text': text.trim()}]},
        ],
        // V18: contexto de pantalla no debe disparar una respuesta vocal del modelo.
        'turnComplete': false,
      },
    });
  }

  /// Envía respuestas de herramientas ejecutadas al stream BidiGenerateContent.
  void sendToolResponse(List<Map<String, dynamic>> functionResponses) {
    final ws = _socket;
    if (_closed || ws == null || functionResponses.isEmpty) return;
    _sendJson({
      'toolResponse': {'functionResponses': functionResponses},
    });
  }

  /// Cierra únicamente el WebSocket actual para reconectar con `sessionResumption`.
  Future<void> disconnectSocketOnly() async {
    _drainTimer?.cancel();
    _drainTimer = null;
    _inflightPcm = 0;
    await _sub?.cancel();
    _sub = null;
    final ws = _socket;
    _socket = null;
    try {
      await ws?.close();
    } catch (_) {}
  }

  void _sendJson(Map<String, dynamic> payload) {
    try {
      _socket?.add(jsonEncode(payload));
    } catch (e) {
      debugPrint('[gemini_live] send error: $e');
    }
  }

  void _handleMessage(dynamic raw) {
    if (_closed) return;
    try {
      for (final event in parseGeminiLiveMessage(raw)) {
        _emit(event);
      }
    } catch (e) {
      debugPrint('[gemini_live] parse error: $e');
    }
  }

  void _emit(GeminiLiveEvent event) {
    if (!_closed && !_events.isClosed) _events.add(event);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await disconnectSocketOnly();
    await _events.close();
  }
}
