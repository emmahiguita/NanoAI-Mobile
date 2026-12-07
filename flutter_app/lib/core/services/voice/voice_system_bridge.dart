import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../platform/desktop_speech_bridge.dart';
import '../nano_runtime_api.dart';

part 'voice_system_bridge_drafts.part.dart';

/// Puente tipado Dart → Kotlin (`com.nanoai/speech`) para captura PCM y acciones del sistema.
///
/// QUÉ HACE:
/// Invoca captura VAD adaptativa (`captureUtterancePcm`), rescate de buffers no transcritos
/// (`consumeUntranscribedPcm`), control multimedia, volumen, linterna, batería y alarmas.
///
/// CÓMO FUNCIONA:
/// Solicita automáticamente permisos de micrófono si Android devuelve `mic_permission_denied`.
///
/// POR QUÉ EXISTE:
/// Mantiene `RuntimeSpeechMixin` y `NanoRuntimeApi` livianos y desacoplados (< 130 líneas).
abstract final class VoiceSystemBridge {
  static const _channel = MethodChannel(NanoRuntimeChannels.speech);

  static Future<bool> mediaControl(String action) =>
      _invokeBool('mediaControl', {'action': action});

  static Future<Map<String, dynamic>> volumeControl(
    String action, {
    String? stream,
  }) => _invokeMap('volumeControl', {
    'action': action,
    if (stream != null && stream.isNotEmpty) 'stream': stream,
  });

  static Future<bool> setTorch(bool enabled) =>
      _invokeBool('setTorch', {'enabled': enabled});

  static Future<Map<String, dynamic>> getBatteryStatus() =>
      _invokeMap('getBatteryStatus');

  static Future<bool> setTimer(int seconds, {String? label}) => _invokeBool(
    'setTimer',
    {'seconds': seconds, if (label != null && label.isNotEmpty) 'label': label},
  );

  static Future<bool> setAlarm(int hour, int minute, {String? label}) =>
      _invokeBool('setAlarm', {
        'hour': hour,
        'minute': minute,
        if (label != null && label.isNotEmpty) 'label': label,
      });

  static Future<bool> dialNumber(String phone) =>
      _invokeBool('dialNumber', {'phone': phone});

  /// Compone un borrador de correo sin permisos ni envío automático (V32).
  static Future<Map<String, dynamic>> composeEmail({
    required String to,
    String subject = '',
    String body = '',
  }) => _VoiceSystemDrafts.composeEmail(to: to, subject: subject, body: body);

  /// Compone un borrador de SMS sin permisos ni envío automático (V32).
  static Future<Map<String, dynamic>> composeSms({
    required String number,
    required String body,
  }) => _VoiceSystemDrafts.composeSms(number: number, body: body);

  /// Abre el calendario del sistema en una fecha/hora para confirmar un evento (V32).
  static Future<Map<String, dynamic>> openCalendarAt(String title, DateTime when) =>
      _VoiceSystemDrafts.openCalendarAt(title, when);

  /// Consulta el tipo de red activa ("wifi", "cellular", "other", "none").
  static Future<String> getNetworkTransport() async {
    if (!kIsWeb && Platform.isWindows) {
      return await DesktopSpeechBridge.invokeString('getNetworkTransport') ??
          'none';
    }
    try {
      return await _channel.invokeMethod<String>('getNetworkTransport') ??
          'unknown';
    } catch (_) {
      return 'unknown';
    }
  }

  /// Captura una frase o párrafo completo en PCM 16kHz vía VAD adaptativo pidiendo permiso si falta.
  static Future<Uint8List?> captureUtterancePcm({
    bool manualDictation = false,
  }) async {
    // V08: el dispatch nativo de escritorio ignora `manualDictation`; traducirlo a
    // umbrales explícitos para no cortar dictados largos a 12s/1.2s de silencio.
    final args = <String, dynamic>{
      'manualDictation': manualDictation,
      if (manualDictation) 'silenceMs': 3000,
      if (manualDictation) 'maxDurationMs': 60000,
    };
    if (!kIsWeb && Platform.isWindows) {
      return DesktopSpeechBridge.invokePcmBytes('captureUtterancePcm', args);
    }
    try {
      return await _channel.invokeMethod<Uint8List>('captureUtterancePcm', args);
    } on PlatformException catch (e) {
      if (e.code == 'mic_permission_denied') {
        final granted = await NanoRuntimeApi.instance.requestRuntimePermissions();
        if (granted) {
          try {
            return await _channel.invokeMethod<Uint8List>(
              'captureUtterancePcm',
              args,
            );
          } catch (_) {}
        }
      }
      debugPrint('[voice_system] captureUtterancePcm error: $e');
      return null;
    } catch (e) {
      debugPrint('[voice_system] captureUtterancePcm error: $e');
      return null;
    }
  }

  /// Recupera el PCM ya hablado cuando una ROM OEM rechaza el pipe `EXTRA_AUDIO_SOURCE`.
  static Future<Uint8List?> consumeUntranscribedPcm() async {
    if (!kIsWeb && Platform.isWindows) {
      return DesktopSpeechBridge.invokePcmBytes('consumeUntranscribedPcm');
    }
    try {
      return await _channel.invokeMethod<Uint8List>('consumeUntranscribedPcm');
    } catch (_) {
      return null;
    }
  }

  /// Captura la pantalla actual como JPEG liviano (~25-45 KB) vía GDI/AccessibilityService.
  static Future<Uint8List?> captureScreenJpeg({
    int maxWidth = 540,
    int quality = 58,
  }) async {
    if (!kIsWeb && Platform.isWindows) {
      return DesktopSpeechBridge.captureScreenJpeg(
        maxDim: maxWidth,
        quality: quality,
      );
    }
    try {
      return await _channel.invokeMethod<Uint8List>('captureScreenJpeg', {
        'maxWidth': maxWidth,
        'quality': quality,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _invokeBool(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    if (!kIsWeb && Platform.isWindows) {
      return DesktopSpeechBridge.invokeBool(method, args);
    }
    try {
      return await _channel.invokeMethod<bool>(method, args) == true;
    } catch (e) {
      debugPrint('[voice_system] $method error: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> _invokeMap(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    if (!kIsWeb && Platform.isWindows) {
      final res = await DesktopSpeechBridge.invokeMap(method, args);
      if (res == null) return const {'ok': false};
      return res.map((k, v) => MapEntry('$k', v));
    }
    try {
      final raw = await _channel.invokeMethod<Object?>(method, args);
      if (raw is Map) return raw.map((k, v) => MapEntry('$k', v));
      return const {'ok': false};
    } catch (e) {
      debugPrint('[voice_system] $method error: $e');
      return {'ok': false, 'error': '$e'};
    }
  }
}
