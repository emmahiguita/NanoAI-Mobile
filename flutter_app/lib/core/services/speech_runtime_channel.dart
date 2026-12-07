/// QUÉ HACE: Canal unificado `com.nanoai/speech` multiplataforma para `RuntimeSpeechMixin`.
/// CÓMO FUNCIONA: En Windows delega en `DesktopSpeechBridge` (Rust/Win32); en móvil en `MethodChannel`.
/// POR QUÉ: Evita duplicar condicionales de plataforma en cada método de voz (< 70 líneas).
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../platform/desktop_speech_bridge.dart';
import 'runtime_channels.dart';

final class SpeechRuntimeChannel {
  const SpeechRuntimeChannel();

  static const _native = MethodChannel(NanoRuntimeChannels.speech);

  bool get _isWin => !kIsWeb && Platform.isWindows;

  Stream<dynamic> get events => _isWin
      ? DesktopSpeechBridge.speechEvents
      : const EventChannel('com.nanoai/speech_partial')
            .receiveBroadcastStream();

  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    if (!_isWin) return _native.invokeMethod<T>(method, arguments);
    if (T == bool) return await DesktopSpeechBridge.invokeBool(method, arguments) as T;
    if (T == int) return await DesktopSpeechBridge.invokeInt(method, arguments) as T;
    if (T == String) {
      return await DesktopSpeechBridge.invokeString(method, arguments) as T?;
    }
    if (T == Uint8List) {
      return await DesktopSpeechBridge.invokePcmBytes(method, arguments) as T?;
    }
    await DesktopSpeechBridge.invokeBool(method, arguments);
    return null;
  }

  /// Libera COM SAPI, captura `waveIn` y reproductor MCI al cerrar escritorio.
  void shutdown() {
    if (_isWin) DesktopSpeechBridge.shutdown();
  }
}
