part of 'device_permissions_section.dart';

/// Solicita permisos de iOS sin recopilar datos ni abrir sesiones del hardware.
abstract final class _IosDevicePermissions {
  static const _channel = MethodChannel('com.nanoai/device_permissions');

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
