// nano_desktop_ios_bridge_service.dart — Gestor Desktop del puente USB iOS (pymobiledevice3 + WDA).
//
// QUÉ HACE:
// Permite a la versión de escritorio (Windows/macOS/Linux) descubrir iPhones conectados
// por USB, verificar el estado HTTP de WebDriverAgent y levantar/detener el túnel TCP
// `ios_tunnel_bridge.py forward` sin requerir consola manual.
//
// CÓMO FUNCIONA:
// Ejecuta `python <bridgeScript> devices|health|forward` usando `dart:io` (`Process.run`
// con timeout para consultas y `Process.start` para el reenvío persistente), garantizando
// limpieza determinista del subproceso en [stopForward] y [dispose].
//
// POR QUÉ EXISTE:
// Aísla la gestión de procesos del sistema operativo fuera de la UI y del runner QA
// cumpliendo SRP, Clean Architecture y el límite estricto `< 200` líneas.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Información básica de un iPhone físico conectado por USB.
final class NanoIosUsbDevice {
  const NanoIosUsbDevice({
    required this.udid,
    required this.name,
    required this.iosVersion,
    required this.productType,
  });

  final String udid;
  final String name;
  final String iosVersion;
  final String productType;
}

/// Resultado de verificación HTTP del servidor WebDriverAgent reenviado.
final class NanoIosBridgeHealth {
  const NanoIosBridgeHealth({
    required this.ok,
    required this.url,
    required this.detail,
  });

  final bool ok;
  final String url;
  final String detail;
}

/// Controlador de ciclo de vida del puente USB iOS para escritorio.
final class NanoDesktopIosBridgeService {
  NanoDesktopIosBridgeService({
    String? scriptPath,
    this.pythonExecutable = 'python',
  }) : _explicitScriptPath = scriptPath;

  final String? _explicitScriptPath;
  final String pythonExecutable;
  Process? _forwardProcess;
  String _activeUdid = '';
  int _activeLocalPort = 8100;

  /// Indica si el subproceso de reenvío TCP `usbmux forward` está corriendo.
  bool get isForwarding => _forwardProcess != null;

  /// UDID del iPhone actualmente enlazado por el túnel, o vacío si está detenido.
  String get activeUdid => _activeUdid;

  /// URL base local de WebDriverAgent para pasar a [NanoQaDriverFactory.create].
  String get localWdaBaseUrl => 'http://127.0.0.1:$_activeLocalPort';

  /// Lista los iPhones físicos detectados por USB vía `pymobiledevice3`.
  Future<({bool ok, List<NanoIosUsbDevice> devices, String error})> listDevices() async {
    final script = _resolveScriptPath();
    if (script == null) {
      return (ok: false, devices: const <NanoIosUsbDevice>[], error: 'No se encontró ios_tunnel_bridge.py.');
    }
    final res = await _runJsonCommand([script, 'devices']);
    if (res == null || res['ok'] != true) {
      final err = (res?['error'] ?? 'Error consultando dispositivos iOS USB.').toString();
      return (ok: false, devices: const <NanoIosUsbDevice>[], error: err);
    }
    final rawList = res['devices'];
    final devices = <NanoIosUsbDevice>[
      if (rawList is List)
        for (final item in rawList.whereType<Map>())
          NanoIosUsbDevice(
            udid: (item['udid'] ?? '').toString(),
            name: (item['name'] ?? 'iPhone').toString(),
            iosVersion: (item['iosVersion'] ?? '').toString(),
            productType: (item['productType'] ?? '').toString(),
          ),
    ];
    return (ok: true, devices: devices, error: '');
  }

  /// Comprueba si WebDriverAgent responde en `http://127.0.0.1:[port]/status`.
  Future<NanoIosBridgeHealth> checkWdaHealth({int port = 8100}) async {
    final script = _resolveScriptPath();
    final url = 'http://127.0.0.1:$port/status';
    if (script == null) {
      return NanoIosBridgeHealth(ok: false, url: url, detail: 'No se encontró ios_tunnel_bridge.py.');
    }
    final res = await _runJsonCommand([script, 'health', '--port', '$port']);
    final ok = res?['ok'] == true;
    final detail = ok
        ? 'WDA activo en $url'
        : (res?['error'] ?? 'WDA no responde en $url').toString();
    return NanoIosBridgeHealth(ok: ok, url: url, detail: detail);
  }

  /// Inicia el túnel TCP `localPort -> remotePort` hacia el iPhone [udid].
  Future<bool> startForward({
    required String udid,
    int localPort = 8100,
    int remotePort = 8100,
  }) async {
    if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) return false;
    final script = _resolveScriptPath();
    if (script == null || udid.trim().isEmpty) return false;

    await stopForward();
    try {
      final args = [script, 'forward', '--udid', udid.trim(), '--local-port', '$localPort', '--remote-port', '$remotePort'];
      final proc = await Process.start(pythonExecutable, args);
      _forwardProcess = proc;
      _activeUdid = udid.trim();
      _activeLocalPort = localPort;

      // Si el subproceso muere inesperadamente, limpia el estado interno sin fugas.
      unawaited(proc.exitCode.then((_) {
        if (_forwardProcess == proc) {
          _forwardProcess = null;
          _activeUdid = '';
        }
      }));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Detiene el túnel USB activo de forma determinista.
  Future<void> stopForward() async {
    final proc = _forwardProcess;
    _forwardProcess = null;
    _activeUdid = '';
    if (proc == null) return;
    proc.kill(ProcessSignal.sigterm);
    await proc.exitCode.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        proc.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
  }

  /// Libera el subproceso al cerrar el servicio o la app de escritorio.
  Future<void> dispose() => stopForward();

  Future<Map<String, dynamic>?> _runJsonCommand(List<String> args) async {
    try {
      final result = await Process.run(pythonExecutable, args).timeout(const Duration(seconds: 12));
      final out = result.stdout.toString().trim();
      if (out.isEmpty) return null;
      final lastLine = out.split('\n').last.trim();
      final decoded = jsonDecode(lastLine);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String? _resolveScriptPath() {
    final sep = Platform.pathSeparator;
    final cwd = Directory.current.path;
    final rel = 'nanoRUNTIME${sep}ios_bridge${sep}ios_tunnel_bridge.py';
    final candidates = <String>[
      if (_explicitScriptPath != null && _explicitScriptPath.trim().isNotEmpty) _explicitScriptPath,
      '$cwd$sep..$sep..$sep$rel',
      '$cwd$sep$rel',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return File(path).absolute.path;
    }
    return null;
  }
}
