// pcapdroid_controller.dart — Captura en vivo del propio dispositivo vía PCAPdroid.
// QUÉ HACE: Controla PCAPdroid por su API oficial (start/stop/status) y recibe el
//   tráfico por UDP exporter en 127.0.0.1, escribiéndolo a un `.pcap` válido.
// CÓMO FUNCIONA: MethodChannel nativo para lanzar CaptureCtrl (con consentimiento del
//   usuario) y RawDatagramSocket en loopback para conservar los registros PCAP.
// POR QUÉ EXISTE: Da tráfico en vivo real sin root y sin duplicar un VpnService (< 199L).
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'pcap_capture_bridge.dart';
import 'pcap_live_session.dart';

/// Controlador de PCAPdroid para captura en vivo del dispositivo (sin root).
abstract final class PcapdroidController {
  static const _channel = MethodChannel('dev.nanoai.mobile/pcapdroid');
  static PcapLiveSession? _active;
  static bool _starting = false;

  /// Indica si la captura en vivo está activa.
  static bool get isRecording => _active?.running == true;

  /// Comprueba si PCAPdroid está instalado en el dispositivo.
  static Future<bool> isInstalled() async {
    try {
      return await _channel.invokeMethod<bool>('isInstalled') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Abre PCAPdroid para instalar o revisar sus permisos de control.
  static Future<bool> open() async {
    try {
      return await _channel.invokeMethod<bool>('open') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Inicia captura UDP exporter y escribe el pcap en `captures/live_<ts>.pcap`.
  /// [dumpExtensions] incluye metadatos de UID/app de PCAPdroid; [blockQuic] fuerza TLS/TCP.
  static Future<PcapLiveResult> start({
    String? appFilter,
    bool dumpExtensions = true,
    bool blockQuic = false,
  }) async {
    if (_starting || _active != null) {
      throw StateError(
        'Ya hay una captura activa. Ejecuta captura:stop primero.',
      );
    }
    _starting = true;
    try {
      return await _startSession(
        appFilter,
        dumpExtensions: dumpExtensions,
        blockQuic: blockQuic,
      );
    } finally {
      _starting = false;
    }
  }

  /// Prepara el receptor antes de solicitar el inicio a Android para conservar
  /// el primer datagrama, que contiene el formato de todos los registros.
  static Future<PcapLiveResult> _startSession(
    String? appFilter, {
    required bool dumpExtensions,
    required bool blockQuic,
  }) async {
    if (!await isInstalled()) {
      throw StateError(
        'PCAPdroid no está instalado. Instálalo desde Play Store.',
      );
    }
    final base = await getApplicationSupportDirectory();
    final dir = PcapCaptureBridge.ensureCapturesDir(base.path);
    if (dir == null) throw StateError('No se pudo crear captures/.');
    final file = File(
      '${dir.path}/live_${DateTime.now().microsecondsSinceEpoch}.pcap',
    );
    final socket = await RawDatagramSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final sink = file.openWrite();
    final session = PcapLiveSession(
      file.path,
      socket.port,
      socket,
      sink,
      DateTime.now(),
    );
    socket.listen((event) {
      if (event != RawSocketEvent.read || !session.running) return;
      final d = socket.receive();
      if (d != null) session.receive(d);
    });
    try {
      final res = await _channel.invokeMethod<Map>('start', {
        'port': socket.port,
        'dumpExtensions': dumpExtensions,
        'blockQuic': blockQuic,
        if (appFilter != null && appFilter.trim().isNotEmpty)
          'appFilter': appFilter.trim(),
      });
      if (res == null || res['ok'] != true) {
        await _close(session);
        if (await file.exists()) await file.delete();
        throw StateError(
          'PCAPdroid rechazó el inicio (consentimiento o VPN ocupada).',
        );
      }
    } catch (e) {
      if (session.running) await _close(session);
      if (await file.exists()) await file.delete();
      rethrow;
    }
    _active = session;
    return PcapLiveResult(
      path: session.path,
      bytes: 0,
      packets: 0,
      elapsed: Duration.zero,
      message:
          'Captura iniciada en 127.0.0.1:${session.port}. '
          'Aprueba el diálogo de PCAPdroid si aparece.',
    );
  }

  /// Cierra la sesión local tras la confirmación de Android. Ante un rechazo
  /// conserva la sesión para poder volver a solicitar la parada.
  static Future<PcapLiveResult?> stop() async {
    final session = _active;
    if (session == null) return null;
    final result = await _channel.invokeMethod<Map>('stop');
    if (result?['ok'] != true) {
      throw StateError('PCAPdroid no confirmó la parada. Comprueba su estado.');
    }
    _active = null;
    final elapsed = session.elapsed;
    await _close(session);
    return PcapLiveResult(
      path: session.path,
      bytes: session.bytes,
      packets: session.packets,
      elapsed: elapsed,
      message:
          'Captura detenida: ${session.packets} registros, '
          '${session.bytes} bytes en ${elapsed.inSeconds}s.'
          '${session.truncated ? " Captura parcial por el límite de 64 MiB." : ""}'
          '${session.discarded > 0 ? " Datagramas no válidos descartados: ${session.discarded}." : ""}',
    );
  }

  /// Consulta el estado vía `get_status`. Un rechazo no equivale a estar detenido.
  static Future<String> status() async {
    if (!await isInstalled()) {
      return '[captura] Error: PCAPdroid no está instalado.';
    }
    try {
      final res = await _channel.invokeMethod<Map>('status');
      if (res?['ok'] != true || res?['running'] is! bool) {
        return '[captura] Error: PCAPdroid no confirmó su estado.';
      }
      final running = res?['running'] == true;
      final ver = res?['versionName'] ?? 'desconocida';
      final live = _active;
      return '[captura] PCAPdroid $ver · captura ${running ? "ACTIVA" : "detenida"}'
          '${live != null ? " · sesión Nano: ${live.packets} datagramas" : ""}';
    } on PlatformException catch (e) {
      return '[captura] Error: ${e.message ?? e.code}';
    } on MissingPluginException {
      return '[captura] Error: canal nativo no disponible.';
    }
  }

  /// Cierra socket y sink de una sesión, marcándola como detenida.
  static Future<void> _close(PcapLiveSession session) async {
    session.running = false;
    session.socket.close();
    await session.sink.flush();
    await session.sink.close();
  }
}
