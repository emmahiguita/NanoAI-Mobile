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

/// Obtiene una sola posición foreground con caché breve (90s) y deduplicación concurrente.
/// Evita múltiples despertares de `locationd`/`gpsd` y no persiste coordenadas.
final class DeviceLocationService {
  DeviceLocationService._();

  static final instance = DeviceLocationService._();
  static const Duration _freshWindow = Duration(seconds: 90);

  DeviceLocationFix? _lastFix;
  Future<DeviceLocationFix?>? _inFlight;

  Future<DeviceLocationFix?> locateOnce({bool highAccuracy = false}) {
    final cached = _lastFix;
    if (cached != null && !cached.age.isNegative && cached.age < _freshWindow) {
      return Future<DeviceLocationFix?>.value(cached);
    }
    return _inFlight ??= _locateOnceInternal(highAccuracy: highAccuracy)
        .whenComplete(() => _inFlight = null);
  }

  Future<DeviceLocationFix?> _locateOnceInternal({bool highAccuracy = false}) async {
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

      if (!highAccuracy) {
        final known = await Geolocator.getLastKnownPosition();
        if (known != null) {
          final age = DateTime.now().difference(known.timestamp);
          if (!age.isNegative && age < _freshWindow) {
            return _lastFix = DeviceLocationFix(
              latitude: known.latitude,
              longitude: known.longitude,
              accuracyMeters: known.accuracy,
              capturedAt: known.timestamp,
              isLastKnown: true,
            );
          }
        }
      }

      Position? position;
      var fromCache = false;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: highAccuracy ? LocationAccuracy.high : LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 6),
          ),
        );
      } on Object {
        // Fallback en interiores cuando no hay señal satelital directa (Android/iOS).
        position = await Geolocator.getLastKnownPosition();
        fromCache = position != null;
      }
      if (position == null) return null;
      return _lastFix = DeviceLocationFix(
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
