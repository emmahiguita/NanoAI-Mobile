import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'gemini_live_events.dart';
import 'voice_agent_tools.dart';

export 'gemini_live_events.dart';

/// Cliente WebSocket bidireccional para Gemini Multimodal Live (`BidiGenerateContent`).
///
/// QUÉ HACE: transmite PCM 16kHz en tiempo real y recibe audio PCM 24kHz nativo.
/// CÓMO FUNCIONA: mantiene un WebSocket persistente con VAD automático y barge-in.
/// POR QUÉ: logra prosodia humana y latencia sub-segundo sin STT->LLM->TTS secuencial.
class GeminiLiveClient {
  GeminiLiveClient({
    required this.apiKey,
    this.model = 'models/gemini-2.5-flash-native-audio-preview-12-2025',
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

  Stream<GeminiLiveEvent> get events => _events.stream;
  bool get isConnected => _socket != null && !_closed;

  Future<bool> connect() async {
    if (_closed || apiKey.trim().isEmpty) return false;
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
      _sub = ws.listen(
        _handleMessage,
        onError: (Object err) => _emit(GeminiLiveError('$err')),
        onDone: () {
          if (!_closed) _emit(const GeminiLiveError('Conexión de voz cerrada.'));
        },
        cancelOnError: false,
      );
      _sendJson(_buildSetupPayload());
      return true;
    } catch (e) {
      _emit(GeminiLiveError('No se pudo conectar al stream de voz: $e'));
      return false;
    }
  }

  void sendPcmChunk(Uint8List pcm16k) {
    final ws = _socket;
    if (_closed || ws == null || pcm16k.isEmpty) return;
    _sendJson({
      'realtimeInput': {
        'mediaChunks': [
          {
            'mimeType': 'audio/pcm;rate=16000',
            'data': base64Encode(pcm16k),
          },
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
          {
            'role': 'user',
            'parts': [
              {'text': text.trim()},
            ],
          },
        ],
        'turnComplete': true,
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

  Map<String, dynamic> _buildSetupPayload() {
    final prompt = systemInstruction?.trim().isNotEmpty == true
        ? systemInstruction!.trim()
        : 'Eres Nano, un asistente de voz natural, cercano y ágil en español. '
            'Responde de forma conversacional, directa y humana, sin Markdown ni listas largas. '
            'Si el usuario pide abrir una app, enviar un WhatsApp, buscar en internet, '
            'tomar captura o compartir algo, ejecuta la herramienta correspondiente.';
    return {
      'setup': {
        'model': model,
        if (enableDeviceTools) 'tools': VoiceAgentTools.declarations,
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': voiceName},
            },
          },
        },
        'systemInstruction': {
          'parts': [
            {'text': prompt},
          ],
        },
        'inputAudioTranscription': {},
        'outputAudioTranscription': {},
        'realtimeInputConfig': {
          'automaticActivityDetection': {
            'disabled': false,
            'startOfSpeechSensitivity': 'START_SENSITIVITY_HIGH',
            'endOfSpeechSensitivity': 'END_SENSITIVITY_HIGH',
          },
        },
      },
    };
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
    await _sub?.cancel();
    _sub = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    await _events.close();
  }
}
