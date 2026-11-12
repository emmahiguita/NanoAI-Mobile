import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

part 'device_permissions_card_body.part.dart';
part 'device_permissions_ios.part.dart';

/// Consulta los permisos nativos de cada plataforma y los refresca al volver
/// de Ajustes. Solo Android encadena paneles de permisos especiales.
class DevicePermissionsSection extends StatefulWidget {
  const DevicePermissionsSection({super.key});

  @override
  State<DevicePermissionsSection> createState() =>
      _DevicePermissionsSectionState();
}

class _DevicePermissionsSectionState extends State<DevicePermissionsSection>
    with WidgetsBindingObserver {
  final _runtime = NanoRuntimeApi.instance;
  final _attemptedSpecial = <String>{};
  Map<String, bool> _status = const {};
  Set<String> _limited = const {};
  bool _busy = false;
  bool _grantFlow = false;
  bool _specialPanelOpen = false;
  String? _message;
  static const _androidLabels = <String, (String, IconData)>{
    'microphone': ('Micrófono para dictado', Icons.mic_rounded),
    'media': ('Fotos, vídeo y audio', Icons.perm_media_rounded),
    'accessibility': ('Control asistido de UI', Icons.touch_app_rounded),
    'notificationAccess': (
      'Lectura de notificaciones',
      Icons.notifications_active_rounded,
    ),
    'allFiles': ('Acceso a modelos GGUF', Icons.folder_open_rounded),
  };

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;
  Map<String, (String, IconData)> get _labels =>
      _isIos ? _iosDevicePermissionLabels : _androidLabels;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(_refresh);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al regresar del ajuste del sistema, actualiza estados y continúa el flujo secuencial.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !(_isIos && _busy)) {
      _specialPanelOpen = false;
      _refresh().then((_) {
        if (_grantFlow && mounted) _openNextSpecialPermission();
      });
    }
  }

  /// Sincroniza solo los permisos disponibles en la plataforma activa.
  Future<void> _refresh() async {
    final raw = await _runtime.devicePermissionStatus();
    final location = _isIos && await _IosDevicePermissions.hasLocation();
    if (!mounted) return;
    setState(() {
      _status = {
        for (final key in _labels.keys)
          key: key == 'location' ? location : raw[key] == true,
      };
      _limited = _isIos ? _IosDevicePermissions.limitedFrom(raw['details']) : {};
      if (!_isIos) _busy = false;
    });
  }

  /// Inicia la solicitud encadenada de permisos en tiempo de ejecución y paneles especiales.
  Future<void> _grantAll() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _grantFlow = !_isIos;
      _attemptedSpecial.clear();
      _message = _isIos
          ? 'iOS solicitará los accesos pendientes.'
          : 'Android solicitará los accesos pendientes.';
    });

    if (_isIos) {
      for (final key in _iosDevicePermissionLabels.keys) {
        if (!mounted) return;
        if (_status[key] != true) await _IosDevicePermissions.request(key);
      }
      await _refresh();
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _status.values.every((value) => value)
              ? 'Los permisos necesarios están disponibles.'
              : 'Puedes completar los permisos pendientes en Ajustes.';
        });
      }
      return;
    }
    if (_status['microphone'] != true || _status['media'] != true) {
      await _runtime.requestRuntimePermissions();
      await _refresh();
    }
    await _openNextSpecialPermission();
  }

  /// Abre el siguiente panel especial pendiente que aún no haya sido intentado en este flujo.
  Future<void> _openNextSpecialPermission() async {
    if (!_grantFlow || !mounted || _specialPanelOpen) return;
    final pending = <(String, Future<bool> Function())>[
      ('accessibility', _runtime.openAccessibilitySettings),
      ('notificationAccess', _runtime.openNotificationAccessSettings),
      ('allFiles', _runtime.openAllFilesAccessSettings),
    ];
    for (final (key, open) in pending) {
      if (_status[key] != true && !_attemptedSpecial.contains(key)) {
        _attemptedSpecial.add(key);
        _specialPanelOpen = true;
        setState(() {
          _busy = false;
          _message = 'Activa “${_labels[key]!.$1}” y vuelve.';
        });
        final opened = await open();
        if (!opened && mounted) {
          _specialPanelOpen = false;
          setState(() => _message = 'Android no pudo abrir ese panel.');
          continue;
        }
        return;
      }
    }
    _grantFlow = false;
    final allGranted = _status.values.every((granted) => granted);
    setState(() {
      _busy = false;
      _message = allGranted
          ? 'Todos los permisos están activos.'
          : 'Configuración finalizada.';
    });
  }

  /// Solicita un permiso individual o abre su pantalla de configuración específica.
  Future<void> _openSingle(String key) async {
    HapticFeedback.selectionClick();
    if (_isIos) {
      if (_busy) return;
      setState(() => _busy = true);
      final openSettings =
          _limited.contains(key) || !await _IosDevicePermissions.request(key);
      if (!mounted) return;
      if (openSettings) await _runtime.openAppPermissionSettings();
      await _refresh();
      if (mounted) setState(() => _busy = false);
      return;
    }
    final opened = switch (key) {
      'microphone' || 'media' => await _runtime.requestRuntimePermissions(),
      'accessibility' => await _runtime.openAccessibilitySettings(),
      'notificationAccess' => await _runtime.openNotificationAccessSettings(),
      'allFiles' => await _runtime.openAllFilesAccessSettings(),
      _ => await _runtime.openAppPermissionSettings(),
    };
    if (!opened && mounted) {
      setState(() => _message = 'Android no pudo abrir la solicitud.');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return _DevicePermissionsCardBody(
      colors: colors,
      labels: _labels,
      status: _status,
      limited: _limited,
      busy: _busy,
      message: _message,
      onOpenSingle: _openSingle,
      onGrantAll: _grantAll,
    );
  }
}
