// security_backends.dart — Matriz de capacidades reales por nivel de privilegio.
// QUÉ HACE: Detecta en runtime qué backend existe (Android sin root, Shizuku, root,
//   escritorio) y qué puede hacer de verdad, sin asumir privilegios.
// CÓMO FUNCIONA: Combina Platform, estado de PCAPdroid, Shizuku y binarios del escritorio.
// POR QUÉ EXISTE: Evita prometer capturas o modos que el kernel/hardware no permiten (< 199L).
library;

import 'dart:io';

import 'nano_runtime_api.dart';
import 'pcapdroid_controller.dart';

/// Nivel de privilegio/entorno de un backend.
enum SecurityTier { androidNoRoot, shizuku, root, desktop }

/// Backend disponible y sus capacidades verificadas.
class SecurityBackend {
  final String id;
  final SecurityTier tier;
  final Map<String, bool> capabilities;

  const SecurityBackend(this.id, this.tier, this.capabilities);
}

/// Detección y presentación de backends de seguridad.
abstract final class SecurityBackends {
  /// Detecta los backends aplicables al entorno actual.
  static Future<List<SecurityBackend>> detect() async {
    if (!Platform.isAndroid) {
      return [
        SecurityBackend('desktop', SecurityTier.desktop, {
          'pcapAnalysis': true,
          'tshark': await _hasBinary('tshark'),
          'nmap': await _hasBinary('nmap'),
          'zeek': await _hasBinary('zeek'),
          'suricata': await _hasBinary('suricata'),
          'monitorMode': false,
        }),
      ];
    }
    final backends = <SecurityBackend>[
      SecurityBackend('android-no-root', SecurityTier.androidNoRoot, {
        'vpnCapture': await PcapdroidController.isInstalled(),
        'pcapAnalysis': true,
        'wifiScan': true,
        'perAppUsage': false,
        'lanInventory': false,
        'ssdp': true,
        'mdns': true,
        'rawSockets': false,
        'monitorMode': false,
      }),
    ];
    if (await _shizukuReady()) {
      backends.add(const SecurityBackend('shizuku', SecurityTier.shizuku, {
        'lanNeighbors': true,
        'wifiShellScan': true,
        'netstatsUid': true,
        'shellProbes': true,
        'rawSockets': false,
        'monitorMode': false,
      }));
    }
    backends.add(SecurityBackend('root', SecurityTier.root, {
      'suPresent': _suPresent(),
      'available': false,
      'rawSockets': false,
      'monitorMode': false,
    }));
    return backends;
  }

  /// Reporte legible de la matriz para el bot/terminal.
  static Future<String> report() async {
    final backends = await detect();
    final buf = StringBuffer('=== BACKENDS DE SEGURIDAD (runtime) ===\n');
    for (final backend in backends) {
      buf.writeln('\n[${backend.id} · ${backend.tier.name}]');
      backend.capabilities.forEach((key, value) {
        buf.writeln('- $key: ${value ? "sí" : "no"}');
      });
    }
    return buf.toString().trim();
  }

  /// Detecta el binario `su` sin ejecutarlo (no dispara el prompt de root).
  static bool _suPresent() => [
        '/system/bin/su',
        '/system/xbin/su',
        '/sbin/su',
      ].any((path) => File(path).existsSync());

  static Future<bool> _shizukuReady() async {
    try {
      final status = await NanoRuntimeApi.instance.queryShizukuStatus();
      return status['permissionGranted'] == true || status['binderAlive'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _hasBinary(String name) async {
    try {
      final probe = Platform.isWindows ? 'where' : 'which';
      final result = await Process.run(probe, [name]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
