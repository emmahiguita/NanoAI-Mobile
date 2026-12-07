part of 'device_permissions_section.dart';

/// Solicita permisos de iOS sin recopilar datos ni abrir sesiones del hardware.
abstract final class _IosDevicePermissions {
  static const _channel = MethodChannel('com.nanoai/device_permissions');

  /// Abre Atajos para que la persona configure sus automatizaciones y permisos por acción.
  static Future<bool> openShortcuts() async {
    try {
      return await _channel.invokeMethod<bool>('openShortcuts') == true;
    } on Exception {
      return false;
    }
  }

  /// Explica que iOS concede permisos por acción y luego lleva a la automatización de Atajos.
  static Future<bool> configureShortcuts(BuildContext context) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Automatización en iOS'),
        content: const Text(
          'Abre Atajos > Automatización > Crear automatización personal. Elige un disparador y acciones; cada acción pedirá su propio permiso. Algunas permiten desactivar “Preguntar antes de ejecutar”. También puedes invocar el atajo con Siri.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abrir Atajos'),
          ),
        ],
      ),
    );
    return open == true && await openShortcuts();
  }

  /// Expone el acceso limitado junto al estado utilizable de la tarjeta.
  static Set<String> limitedFrom(Object? details) => {
    if (details is Map)
      for (final entry in details.entries)
        if (entry.key is String && entry.value == 'limited')
          entry.key as String,
  };

  /// Usa el mismo plugin que el clima y solo consulta la autorización de ubicación.
  static Future<bool> hasLocation() async {
    try {
      return _allowsLocation(await Geolocator.checkPermission());
    } on Exception {
      return false;
    }
  }

  /// Pide un permiso pendiente y deja que la pantalla gestione el acceso a Ajustes.
  static Future<bool> request(String permission) async {
    try {
      if (permission == 'location') {
        final status = await Geolocator.checkPermission();
        if (status != LocationPermission.denied) return _allowsLocation(status);
        return _allowsLocation(await Geolocator.requestPermission());
      }
      return await _channel.invokeMethod<bool>('requestPermission', {
            'permission': permission,
          }) ==
          true;
    } on Exception {
      return false;
    }
  }

  /// Una autorización de primer plano basta para la consulta puntual del clima.
  static bool _allowsLocation(LocationPermission status) =>
      status == LocationPermission.whileInUse ||
      status == LocationPermission.always;
}
