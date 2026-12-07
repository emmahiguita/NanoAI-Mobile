/// QUÉ HACE: Adaptador desktop de voz SAPI, captura `waveIn`, audio MCI y GDI/Win32.
/// CÓMO FUNCIONA: Envuelve `DesktopRustBindings` con tipos Dart esperados y stream RMS real.
/// POR QUÉ: Da funcionalidad nativa completa a `runtime_speech_mixin` y puentes de voz/media.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;

import 'desktop_rust_bindings.dart';

/// Puente único de voz, audio, batería, multimedia y captura de pantalla en Windows.
abstract final class DesktopSpeechBridge {
  static StreamController<double>? _rmsCtrl;
  static Timer? _rmsTimer;
  static final StreamController<dynamic> _eventCtrl =
      StreamController<dynamic>.broadcast();

  /// Stream de eventos compatible con `com.nanoai/speech_partial` (`double` RMS).
  static Stream<dynamic> get speechEvents => _eventCtrl.stream;

  /// Stream de nivel RMS del micrófono Win32 activo mientras haya oyentes.
  static Stream<double> get rmsStream {
    _rmsCtrl ??= StreamController<double>.broadcast(
      onListen: _startRmsPolling,
      onCancel: _stopRmsPolling,
    );
    return _rmsCtrl!.stream;
  }

  static void _startRmsPolling() {
    _rmsTimer?.cancel();
    _rmsTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      final level = DesktopRustBindings.speechRms();
      if (!(_rmsCtrl?.isClosed ?? true)) {
        _rmsCtrl!.add(level);
      }
      if (!_eventCtrl.isClosed) {
        _eventCtrl.add(level);
      }
    });
  }

  static void _stopRmsPolling() {
    _rmsTimer?.cancel();
    _rmsTimer = null;
  }

  static Future<dynamic> _call(String method, [Object? args]) async {
    try {
      final env = await DesktopRustBindings.dispatchSpeech(method, args);
      if (env['ok'] == true) return env['result'];
      debugPrint('[desktop-speech] $method error: ${env['error']}');
      return null;
    } on Object catch (e) {
      debugPrint('[desktop-speech] $method FFI error: $e');
      return null;
    }
  }

  static Future<bool> invokeBool(String method, [Object? args]) async =>
      (await _call(method, args)) == true;

  static Future<int> invokeInt(String method, [Object? args]) async {
    final res = await _call(method, args);
    return res is num ? res.toInt() : 0;
  }

  static Future<String?> invokeString(String method, [Object? args]) async {
    final res = await _call(method, args);
    return res is String ? res : null;
  }

  static Future<Map<dynamic, dynamic>?> invokeMap(
    String method, [
    Object? args,
  ]) async {
    final res = await _call(method, args);
    return res is Map ? Map<dynamic, dynamic>.from(res) : null;
  }

  /// Captura PCM base64 devuelta por `waveIn` y la decodifica a `Uint8List`.
  static Future<Uint8List?> invokePcmBytes(String method, [Object? args]) async {
    final raw = await invokeString(method, args);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = base64Decode(raw);
      return decoded.isEmpty ? null : decoded;
    } catch (_) {
      return null;
    }
  }

  /// Captura pantalla primaria vía GDI Win32 y codifica imagen PNG liviana.
  static Future<Uint8List?> captureScreenJpeg({
    int maxDim = 1024,
    int quality = 80,
  }) async {
    final bgra = await DesktopRustBindings.captureScreenBgra(maxDim: maxDim);
    if (bgra == null || bgra.length <= 8) return null;
    final data = ByteData.sublistView(bgra, 0, 8);
    final w = data.getUint32(0, Endian.little);
    final h = data.getUint32(4, Endian.little);
    if (w == 0 || h == 0 || bgra.length < 8 + w * h * 4) return null;
    final pixels = Uint8List.sublistView(bgra, 8, 8 + w * h * 4);
    final done = Completer<Uint8List?>();
    ui.decodeImageFromPixels(pixels, w, h, ui.PixelFormat.bgra8888, (
      frame,
    ) async {
      try {
        final encoded = await frame.toByteData(format: ui.ImageByteFormat.png);
        done.complete(encoded?.buffer.asUint8List());
      } catch (_) {
        done.complete(null);
      } finally {
        frame.dispose();
      }
    });
    return done.future;
  }

  /// Libera timers y recursos nativos COM/waveIn/MCI al cerrar Windows.
  static void shutdown() {
    _stopRmsPolling();
    _rmsCtrl?.close();
    _rmsCtrl = null;
    DesktopRustBindings.shutdown();
  }
}
