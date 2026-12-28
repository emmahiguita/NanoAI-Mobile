// nano_qa_driver_factory.dart — Fábrica multiplataforma de drivers QA (Android, iOS y Escritorio).
//
// QUÉ HACE:
// Resuelve el [NanoQaExtendedDriver] apropiado según la plataforma en ejecución y el
// destino [NanoQaTargetPlatform]: Android on-device (`AccessibilityService`), iOS on-device
// sideload (`127.0.0.1:8100`) o Escritorio Windows/macOS/Linux controlando un iPhone vía WDA.
//
// CÓMO FUNCIONA:
// En Android usa [NanoAccessibilityQaDriver]; en iOS y Escritorio (cuando el destino es
// `auto` o `iosWda`) instancia [NanoIosWdaQaDriver] y diagnostica disponibilidad real
// contra el endpoint HTTP `/status` de WebDriverAgent sin lanzar `MissingPluginException`.
//
// POR QUÉ EXISTE:
// Centraliza la selección y el diagnóstico de drivers QA para móvil y escritorio en un
// solo punto limpio bajo SRP y límite `< 150` líneas.
library;

import 'dart:io';

import 'package:flutter/services.dart';

import 'nano_accessibility_qa_driver.dart';
import 'nano_ios_wda_qa_driver.dart';
import 'nano_qa_driver.dart';

/// Plataforma objetivo explícita cuando se ejecuta desde Escritorio o en modo multi-dispositivo.
enum NanoQaTargetPlatform {
  auto,
  androidOnDevice,
  iosWda,
}

/// Estado de disponibilidad del motor de automatización QA en el entorno actual.
final class NanoQaDriverStatus {
  const NanoQaDriverStatus({
    required this.platform,
    required this.mode,
    required this.ready,
    required this.detail,
  });

  final String platform;
  final String mode;
  final bool ready;
  final String detail;
}

/// Fábrica centralizada para crear y diagnosticar drivers QA en Android, iOS y Escritorio.
abstract final class NanoQaDriverFactory {
  static const _agentChannel = MethodChannel('com.nanoai/agent');

  /// Indica si el proceso actual corre en un sistema de escritorio (Windows, macOS o Linux).
  static bool get isDesktopHost =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  /// Crea el driver QA adecuado para la plataforma actual o [target].
  static NanoQaExtendedDriver create({
    NanoQaTargetPlatform target = NanoQaTargetPlatform.auto,
    String iosWdaBaseUrl = 'http://127.0.0.1:8100',
    String? evidenceDirPath,
  }) {
    final useIosWda = target == NanoQaTargetPlatform.iosWda ||
        (target == NanoQaTargetPlatform.auto && (Platform.isIOS || isDesktopHost));

    if (useIosWda) {
      return NanoIosWdaQaDriver(
        baseUrl: iosWdaBaseUrl,
        evidenceDirPath: evidenceDirPath,
      );
    }
    return NanoAccessibilityQaDriver();
  }

  /// Diagnostica si el driver real seleccionado está listo para ejecutar suites QA.
  static Future<NanoQaDriverStatus> probeStatus({
    NanoQaTargetPlatform target = NanoQaTargetPlatform.auto,
    String iosWdaBaseUrl = 'http://127.0.0.1:8100',
  }) async {
    final useIosWda = target == NanoQaTargetPlatform.iosWda ||
        (target == NanoQaTargetPlatform.auto && (Platform.isIOS || isDesktopHost));

    if (useIosWda) {
      final driver = NanoIosWdaQaDriver(baseUrl: iosWdaBaseUrl);
      try {
        final reachable = await driver.isAvailable();
        final mode = isDesktopHost
            ? 'desktop_ios_wda_bridge'
            : (iosWdaBaseUrl.contains('127.0.0.1') || iosWdaBaseUrl.contains('localhost')
                ? 'ios_on_device_wda'
                : 'ios_host_wda');
        return NanoQaDriverStatus(
          platform: Platform.operatingSystem,
          mode: mode,
          ready: reachable,
          detail: reachable
              ? 'WebDriverAgent activo en $iosWdaBaseUrl.'
              : 'WDA no responde en $iosWdaBaseUrl. Inicia el túnel USB (ios_tunnel_bridge.py) y WDA en el iPhone.',
        );
      } finally {
        driver.dispose();
      }
    }

    try {
      final raw = await _agentChannel.invokeMapMethod<String, dynamic>('getStatus');
      final enabled = raw?['enabled'] == true;
      return NanoQaDriverStatus(
        platform: Platform.operatingSystem,
        mode: 'android_accessibility',
        ready: enabled,
        detail: enabled
            ? 'Servicio de Accesibilidad Nano activo.'
            : (raw?['reason']?.toString() ?? 'Servicio de Accesibilidad desactivado.'),
      );
    } on MissingPluginException {
      return NanoQaDriverStatus(
        platform: Platform.operatingSystem,
        mode: 'unsupported',
        ready: false,
        detail: 'Canal nativo Android no disponible en ${Platform.operatingSystem}.',
      );
    }
  }
}
