import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Nombres de canales — espejo Dart de `ChannelNames.kt`.
///
/// Frontera única Flutter↔NanoRuntime. Los servicios de dominio deben llamar
/// a [NanoRuntimeApi] (o usar estas constantes) en vez de repetir strings.
abstract final class NanoRuntimeChannels {
  static const runtime = 'com.nanoai/runtime';
  static const execBin = 'com.nanoai/exec_bin';
  static const pty = 'com.nanoai/pty';
  static const deviceMetrics = 'com.nanoai/device_metrics';
  static const navigation = 'com.nanoai/navigation';
  static const agent = 'com.nanoai/agent';
  static const engine = 'com.nanoai/engine';
  static const modelStorage = 'com.nanoai/model_storage';
  static const notifications = 'com.nanoai/notifications';
  static const devicePermissions = 'com.nanoai/device_permissions';
  static const speech = 'com.nanoai/speech';
  static const liveAudio = 'com.nanoai/live_audio';
  static const liveAudioMic = 'com.nanoai/live_audio_mic';
  static const mediaCapture = 'com.nanoai/media_capture';
  static const system = 'com.nanoai/system';
  static const languageAssist = 'com.nanoai/language_assist';
  static const performance = 'com.nanoai/performance';
  static const thermalEvents = 'com.nanoai/thermal_events';
}

/// Resultado del handshake de runtime.
class RuntimeInfo {
  /// false cuando el runtime no responde (tests, desktop, engine sin nativo).
  final bool available;

  /// Versión reportada por `getRuntimeVersion`. 0 si no disponible.
  final int version;

  /// Capacidades reportadas por `getCapabilities`.
  final Set<String> capabilities;

  /// Warning no fatal cuando las versiones Dart/nativo difieren.
  final String? warning;

  const RuntimeInfo({
    required this.available,
    required this.version,
    required this.capabilities,
    this.warning,
  });

  const RuntimeInfo.unavailable()
      : available = false,
        version = 0,
        capabilities = const {},
        warning = null;

  bool supports(String capability) => capabilities.contains(capability);
}

/// Invocaciones seguras compartidas sobre [MethodChannel] para evitar repetir
/// bloques `try/catch` en cada método del runtime.
mixin RuntimeChannelSupport {
  Future<bool> invokeBool(
    MethodChannel channel,
    String method, [
    dynamic arguments,
  ]) async {
    try {
      return await channel.invokeMethod<bool>(method, arguments) == true;
    } catch (e) {
      debugPrint('[runtime] $method error: $e');
      return false;
    }
  }

  Future<Map<dynamic, dynamic>?> invokeMapNullable(
    MethodChannel channel,
    String method, [
    dynamic arguments,
  ]) async {
    try {
      return await channel.invokeMethod<Map<dynamic, dynamic>>(
        method,
        arguments,
      );
    } catch (e) {
      debugPrint('[runtime] $method error: $e');
      return null;
    }
  }

  Future<Map<dynamic, dynamic>> invokeMapOrEmpty(
    MethodChannel channel,
    String method, [
    dynamic arguments,
  ]) async {
    return (await invokeMapNullable(channel, method, arguments)) ?? const {};
  }

  Future<List<dynamic>> invokeListOrEmpty(
    MethodChannel channel,
    String method, [
    dynamic arguments,
  ]) async {
    try {
      return await channel.invokeListMethod<dynamic>(method, arguments) ??
          const [];
    } catch (e) {
      debugPrint('[runtime] $method error: $e');
      return const [];
    }
  }
}
