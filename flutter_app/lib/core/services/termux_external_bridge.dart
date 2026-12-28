// termux_external_bridge.dart — Puente opcional RUN_COMMAND hacia Termux y diagnóstico Phantom Process Killer.
// QUÉ HACE: Consulta `TermuxBridgeChannelHandler` para conocer si Termux externo está listo,
//   evaluar el riesgo del Phantom Process Killer (Android 12-15+) y optimización de batería,
//   y despachar comandos en segundo plano a `com.termux/.app.RunCommandService`.
// CÓMO FUNCIONA: Invoca el MethodChannel `dev.nanoai.mobile/termux_bridge` con fallback seguro
//   en plataformas no Android o cuando el canal nativo no está registrado.
// POR QUÉ EXISTE: Aporta diagnóstico honesto de límites del SO y puente opcional Termux (< 115L).
library;

import 'dart:io';
import 'package:flutter/services.dart';

/// Estado verificado del puente Termux externo y salud de subprocesos Android.
class TermuxBridgeStatus {
  final bool termuxInstalled;
  final bool hasRunCommandPermission;
  final int sdkInt;
  final bool phantomProcessRisk;
  final bool ignoringBatteryOptimizations;

  const TermuxBridgeStatus({
    required this.termuxInstalled,
    required this.hasRunCommandPermission,
    required this.sdkInt,
    required this.phantomProcessRisk,
    required this.ignoringBatteryOptimizations,
  });

  bool get canRunExternal => termuxInstalled && hasRunCommandPermission;
}

/// Fachada Dart para el puente Termux `RUN_COMMAND` y diagnóstico de Phantom Process Killer.
abstract final class TermuxExternalBridge {
  static const _channel = MethodChannel('dev.nanoai.mobile/termux_bridge');

  /// Inspecciona el entorno Android real; devuelve `null` fuera de Android o sin canal.
  static Future<TermuxBridgeStatus?> inspect() async {
    if (!Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('inspectEnvironment');
      if (raw == null) return null;
      return TermuxBridgeStatus(
        termuxInstalled: raw['termuxInstalled'] == true,
        hasRunCommandPermission: raw['hasRunCommandPermission'] == true,
        sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
        phantomProcessRisk: raw['phantomProcessRisk'] == true,
        ignoringBatteryOptimizations: raw['ignoringBatteryOptimizations'] == true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Envía un comando en segundo plano al `RunCommandService` de Termux externo.
  static Future<({bool ok, String message})> runCommand({
    required String executablePath,
    List<String> arguments = const [],
    String? workDir,
  }) async {
    if (!Platform.isAndroid) {
      return (ok: false, message: 'Termux RUN_COMMAND solo está disponible en Android.');
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('runCommand', {
        'path': executablePath,
        'arguments': arguments,
        if (workDir != null && workDir.isNotEmpty) 'workDir': workDir,
      });
      return (
        ok: raw?['ok'] == true,
        message: raw?['message']?.toString() ?? 'Sin respuesta del puente Termux.',
      );
    } on PlatformException catch (e) {
      return (ok: false, message: e.message ?? e.code);
    } on MissingPluginException {
      return (ok: false, message: 'Canal nativo termux_bridge no disponible.');
    }
  }

  /// Formatea un diagnóstico legible sobre Termux externo, batería y Phantom Process Killer.
  static String formatHealthSummary(TermuxBridgeStatus s) {
    final buf = StringBuffer()
      ..writeln('  • Termux externo: ${s.termuxInstalled ? (s.hasRunCommandPermission ? "instalado + permiso RUN_COMMAND" : "instalado (falta permiso RUN_COMMAND)") : "no instalado"}')
      ..writeln('  • Optimización de batería: ${s.ignoringBatteryOptimizations ? "exenta [OK]" : "activa (puede suspender procesos Linux en 2.º plano)"}');
    if (s.phantomProcessRisk) {
      buf.writeln(
        '  • Android API ${s.sdkInt} (Phantom Process Killer): límite global de 32 subprocesos. '
        'Si PRoot/Termux se corta, desactiva en Opciones de desarrollador o vía ADB: '
        '"adb shell device_config put activity_manager max_phantom_processes 2147483647".',
      );
    }
    return buf.toString().trimRight();
  }
}
