import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

part 'device_permissions_card_body.part.dart';

/// Coordinador de estado y ciclo de vida para los permisos del dispositivo Android.
///
/// 1. Qué hace: Consulta, solicita y sincroniza el estado de los 5 permisos clave del
///    dispositivo (micrófono, multimedia, accesibilidad, notificaciones y archivos GGUF).
/// 2. Para qué sirve: Mantiene actualizados los indicadores de permisos al volver de los
///    paneles del sistema operativo y guía la concesión secuencial de permisos especiales.
/// 3. Cómo funciona: Implementa [WidgetsBindingObserver] para detectar `AppLifecycleState.resumed`
///    y delega el renderizado visual a `_DevicePermissionsCardBody`.
/// 4. Entradas y salidas: No recibe parámetros; invoca métodos asíncronos de [NanoRuntimeApi].
/// 5. Dependencias: [NanoRuntimeApi], [WidgetsBindingObserver], [NanoThemeExtension].
/// 6. Estado modificado: Gestiona `_status`, `_busy`, `_grantFlow`, `_specialPanelOpen` y `_message`.
/// 7. Errores controlados: Verifica `mounted` tras cada llamada nativa y captura aperturas fallidas.
/// 8. Responsabilidad arquitectónica: Capa Presentation (Stateful coordinator de permisos).
class DevicePermissionsSection extends StatefulWidget {
  const DevicePermissionsSection({super.key});

  @override
  State<DevicePermissionsSection> createState() =>
      _DevicePermissionsSectionState();
}

class _DevicePermissionsSectionState extends State<DevicePermissionsSection>
    with WidgetsBindingObserver {
  final _runtime = NanoRuntimeApi.instance;
  final Set<String> _attemptedSpecial = {};
  Map<String, bool> _status = const {};
  bool _busy = false;
  bool _grantFlow = false;
  bool _specialPanelOpen = false;
  String? _message;

  static const _labels = <String, (String, IconData)>{
    'microphone': ('Micrófono para dictado', Icons.mic_rounded),
    'media': ('Fotos, vídeo y audio', Icons.perm_media_rounded),
    'accessibility': ('Control asistido de UI', Icons.touch_app_rounded),
    'notificationAccess': (
      'Lectura de notificaciones',
      Icons.notifications_active_rounded,
    ),
    'allFiles': ('Acceso a modelos GGUF', Icons.folder_open_rounded),
  };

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
    if (state == AppLifecycleState.resumed) {
      _specialPanelOpen = false;
      _refresh().then((_) {
        if (_grantFlow && mounted) _openNextSpecialPermission();
      });
    }
  }

  /// Sincroniza el mapa de permisos concedidos desde el canal nativo Android.
  Future<void> _refresh() async {
    final raw = await _runtime.devicePermissionStatus();
    if (!mounted) return;
    setState(() {
      _status = {for (final key in _labels.keys) key: raw[key] == true};
      _busy = false;
    });
  }

  /// Inicia la solicitud encadenada de permisos en tiempo de ejecución y paneles especiales.
  Future<void> _grantAll() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _grantFlow = true;
      _attemptedSpecial.clear();
      _message = 'Android solicitará los accesos pendientes.';
    });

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
      busy: _busy,
      message: _message,
      onOpenSingle: _openSingle,
      onGrantAll: _grantAll,
    );
  }
}
