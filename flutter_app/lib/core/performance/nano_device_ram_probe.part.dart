part of 'nano_device_performance_tier.dart';

/// QUÉ HACE: Lee la RAM total del sistema en Android (`/proc/meminfo`) e iOS (`device_metrics`).
/// CÓMO FUNCIONA: Usa lectura de archivo local en Android y MethodChannel en iOS con fallback `0`.
/// POR QUÉ: Mantiene `nano_device_performance_tier.dart` enfocado en presupuestos (< 200 líneas).
extension _NanoDeviceRamProbe on NanoDevicePerformanceTier {
  Future<double> _readChannelTotalRamGb() async {
    try {
      final map = await const MethodChannel('com.nanoai/device_metrics')
          .invokeMapMethod<String, dynamic>('getMetrics');
      final mb = (map?['ramTotalMb'] as num?)?.toDouble() ?? 0;
      return mb > 0 ? mb / 1024.0 : 0;
    } catch (e) {
      debugPrint('[NanoDevicePerformanceTier] channel RAM check unavailable: $e');
      return 0;
    }
  }

  Future<double> _readAndroidTotalRamGb() async {
    try {
      final text = await File('/proc/meminfo').readAsString();
      final match = RegExp(r'MemTotal:\s+(\d+)\s+kB').firstMatch(text);
      if (match == null) return 0;
      return (double.tryParse(match.group(1)!) ?? 0) / (1024.0 * 1024.0);
    } catch (e) {
      debugPrint('[NanoDevicePerformanceTier] /proc/meminfo unavailable: $e');
      return 0;
    }
  }
}
