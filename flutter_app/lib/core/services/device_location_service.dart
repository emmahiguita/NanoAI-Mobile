/// QUÉ HACE: Obtiene una posición GNSS/Fused adaptativa en primer plano (Android e iOS).
/// CÓMO FUNCIONA: Intenta alta precisión con timeout acotado y degrada a última posición conocida,
///                exponiendo precisión horizontal y antigüedad del fix sin inventar coordenadas.
/// POR QUÉ EXISTE: Evita sustituciones silenciosas y permite mostrar calidad real del GPS en el mapa.
library;

import 'package:geolocator/geolocator.dart';

final class DeviceLocationFix {
  const DeviceLocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.capturedAt,
    this.isLastKnown = false,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime capturedAt;
  final bool isLastKnown;

  /// Antigüedad del fix respecto al reloj actual.
  Duration get age => DateTime.now().difference(capturedAt);
}

/// Obtiene una sola posición foreground por una petición explícita del Chat.
/// No observa movimientos y no persiste coordenadas.
final class DeviceLocationService {
  DeviceLocationService._();

  static final instance = DeviceLocationService._();

  Future<DeviceLocationFix?> locateOnce() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      Position? position;
      var fromCache = false;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 6),
          ),
        );
      } on Object {
        // Fallback en interiores cuando no hay señal satelital directa (Android/iOS).
        position = await Geolocator.getLastKnownPosition();
        fromCache = position != null;
      }
      if (position == null) return null;
      return DeviceLocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        capturedAt: position.timestamp,
        isLastKnown: fromCache,
      );
    } on Object {
      // Incluye permiso revocado durante la llamada y GPS sin fix.
      return null;
    }
  }
}
