// runtime_ports.dart — Puertos segregados (ISP/DIP) sobre el runtime nativo Android/iOS.
//
// QUÉ HACE:
// Define interfaces estrechas por capacidad ([SpeechRuntimePort], [PermissionsRuntimePort],
// [NotificationsRuntimePort], [AgentVisionRuntimePort]) que implementa [NanoRuntimeApi].
//
// CÓMO FUNCIONA:
// Cada feature o caso de uso declara dependencia únicamente del puerto que consume
// (inyectado vía Riverpod en `nano_runtime_ports_provider.dart`), evitando acoplarse
// a los 8 mixins completos del singleton `NanoRuntimeApi.instance`.
//
// POR QUÉ:
// Aplica Interface Segregation Principle (ISP) y Dependency Inversion Principle (DIP)
// sin romper compatibilidad con llamadores heredados (< 100 líneas).
library;

import 'dart:typed_data';

/// Puerto estrecho para reconocimiento de voz, síntesis TTS y notas de audio.
abstract interface class SpeechRuntimePort {
  Future<String?> startVoiceRecognition({String language = 'es-ES'});
  Future<void> cancelVoiceRecognition();
  Future<bool> speak(String text);
  Future<bool> speakAndWait(String text, {bool onlineVoice = false});
  Future<bool> stopSpeech();
  Future<String?> startRecordingAudio();
  Future<String?> stopRecordingAudio();
  Future<bool> cancelRecordingAudio();
  Future<String?> convertAudioToWav(String inputPath, {String? outputPath});
}

/// Puerto estrecho para permisos Android, Shizuku y sideload privilegiado.
abstract interface class PermissionsRuntimePort {
  Future<Map<dynamic, dynamic>> devicePermissionStatus();
  Future<Map<dynamic, dynamic>> queryShizukuStatus();
  Future<bool> shizukuRequestPermission();
  Future<bool> shizukuInstall(String apkPath);
  Future<Map<dynamic, dynamic>> shizukuQueryPackage(String packageName);
  Future<bool> openAccessibilitySettings();
  Future<bool> openNotificationAccessSettings();
}

/// Puerto estrecho para lectura de notificaciones activas del sistema.
abstract interface class NotificationsRuntimePort {
  Future<List<dynamic>> listActiveNotifications();
}

/// Puerto estrecho para percepción visual on-device (snapshots y etiquetas ML Kit).
abstract interface class AgentVisionRuntimePort {
  Future<Map<dynamic, dynamic>?> agentDumpAtomicSnapshot({
    bool includeScreenshot = true,
  });
  Future<List<dynamic>> visionLabel(Uint8List pngBytes);
}
