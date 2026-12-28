import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Permisos de Android, estado del sistema, intents http/https y acciones
/// tipadas de Shizuku (`com.nanoai/device_permissions`).
mixin RuntimePermissionsMixin on RuntimeChannelSupport {
  static const _devicePermissions = MethodChannel(
    NanoRuntimeChannels.devicePermissions,
  );

  Future<Map<dynamic, dynamic>> devicePermissionStatus() =>
      invokeMapOrEmpty(_devicePermissions, 'status');

  /// Estado factual de Shizuku (pasivo, sin abrir diálogos).
  Future<Map<dynamic, dynamic>> queryShizukuStatus() =>
      invokeMapOrEmpty(_devicePermissions, 'queryShizukuStatus');

  /// Solicita emparejamiento/autorización con Shizuku al usuario.
  Future<bool> shizukuRequestPermission() =>
      invokeBool(_devicePermissions, 'shizukuRequestPermission');

  /// Estado factual del sistema (media reproduciéndose, Bluetooth/WiFi).
  Future<Map<dynamic, dynamic>> systemState() =>
      invokeMapOrEmpty(_devicePermissions, 'systemState');

  /// Abre una URL externa (solo http/https) mediante intent VIEW.
  Future<bool> openUrl(String url, {String? packageName}) =>
      invokeBool(_devicePermissions, 'openUrl', {
        'url': url,
        if (packageName != null && packageName.isNotEmpty)
          'packageName': packageName,
      });

  Future<bool> shizukuForceStop(String packageName) =>
      invokeBool(_devicePermissions, 'shizukuForceStop', {
        'packageName': packageName,
      });

  Future<bool> shizukuInstall(String apkPath) =>
      invokeBool(_devicePermissions, 'shizukuInstall', {'apkPath': apkPath});

  Future<bool> shizukuGrantPermission(
    String packageName,
    String permission,
  ) =>
      invokeBool(_devicePermissions, 'shizukuGrantPermission', {
        'packageName': packageName,
        'permission': permission,
      });

  /// Consulta metadatos de paquete con privilegios (`cmd package dump`).
  Future<Map<dynamic, dynamic>> shizukuQueryPackage(String packageName) async {
    try {
      return await _devicePermissions.invokeMethod<Map<dynamic, dynamic>>(
            'shizukuQueryPackage',
            {'packageName': packageName},
          ) ??
          const {};
    } catch (e) {
      debugPrint('[runtime] shizukuQueryPackage error: $e');
      return const {'ok': false, 'code': 'CHANNEL_ERROR'};
    }
  }

  Future<bool> requestRuntimePermissions() =>
      invokeBool(_devicePermissions, 'requestRuntime');

  Future<bool> openAccessibilitySettings() =>
      invokeBool(_devicePermissions, 'openAccessibility');

  Future<bool> openNotificationAccessSettings() =>
      invokeBool(_devicePermissions, 'openNotificationAccess');

  Future<bool> openAllFilesAccessSettings() =>
      invokeBool(_devicePermissions, 'openAllFilesAccess');

  Future<bool> openAppPermissionSettings() =>
      invokeBool(_devicePermissions, 'openAppDetails');

  /// Abre la app Atajos en iOS para configurar automatizaciones personales.
  Future<bool> iosOpenShortcuts() =>
      invokeBool(_devicePermissions, 'openShortcuts');

  /// Solicita un permiso nativo iOS (`microphone`, `camera`, etc.) por canal único.
  Future<bool> iosRequestPermission(String permission) =>
      invokeBool(_devicePermissions, 'requestPermission', {
        'permission': permission,
      });
}
