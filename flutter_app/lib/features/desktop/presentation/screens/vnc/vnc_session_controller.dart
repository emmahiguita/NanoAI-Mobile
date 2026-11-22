import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:nanoai/core/services/package_service.dart';
import 'package:nanoai/core/services/rootfs_manager.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

import 'vnc_connection_helper.dart';

enum VncConnState { connecting, connected, reconnecting, failed }

/// Controlador de sesión RFB 3.8: conexión, reconexión exponencial, frames GPU
/// y adaptación automática de geometría cuando cambia la orientación.
class VncSessionController extends ChangeNotifier {
  static const int maxReconnectAttempts = 7;

  final int port;
  final RootfsManager rootfs;
  final PackageService pkg;
  final Future<String> Function() loadPassword;
  final void Function(int fbW, int fbH) onFirstFrameSize;
  final VoidCallback onConnectedSuccess;

  VncClient? client;
  ui.Image? frame;
  bool busy = false;
  bool connected = false;
  bool initialized = false;
  bool adapting = false;
  int adaptCount = 0;
  int fbWidth = 0;
  int fbHeight = 0;
  int reconnectAttempts = 0;
  VncConnState connState = VncConnState.connecting;
  String status = 'Comprobando servicio VNC';
  String detail = '';

  int _connectToken = 0;
  Timer? _reconnectTimer;
  bool _disposed = false;

  VncSessionController({
    required this.port,
    required this.rootfs,
    required this.pkg,
    required this.loadPassword,
    required this.onFirstFrameSize,
    required this.onConnectedSuccess,
  }) {
    detail = 'Conectando a 127.0.0.1:$port vía RFB 3.8.';
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    client?.disconnect();
    frame?.dispose();
    frame = null;
    super.dispose();
  }

  void resetAndConnect() {
    reconnectAttempts = 0;
    connect();
  }

  Future<void> adaptToViewArea() async {
    if (adapting || adaptCount >= 3 || _disposed) return;
    adapting = true;
    adaptCount++;
    frame?.dispose();
    frame = null;
    status = 'Adaptando pantalla...';
    detail = 'Reiniciando escritorio con la orientación actual.';
    busy = true;
    connected = false;
    fbWidth = 0;
    fbHeight = 0;
    client?.disconnect();
    client = null;
    notifyListeners();
    try {
      await pkg.stopDesktop();
      await Future.delayed(const Duration(milliseconds: 700));
    } finally {
      adapting = false;
      if (!_disposed) connect();
    }
  }

  void scheduleReconnect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    if (reconnectAttempts >= maxReconnectAttempts) {
      connState = VncConnState.failed;
      busy = false;
      connected = false;
      status = 'Conexión perdida';
      detail = 'Agotados $maxReconnectAttempts intentos. Toca Reconectar.';
      notifyListeners();
      return;
    }
    reconnectAttempts++;
    final seconds = math.min(math.pow(2, reconnectAttempts - 1).toInt(), 30);
    connState = VncConnState.reconnecting;
    busy = true;
    status = 'Reconectando...';
    detail = 'Intento $reconnectAttempts/$maxReconnectAttempts';
    notifyListeners();
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (!_disposed) connect();
    });
  }

  Future<void> connect() async {
    if ((busy && connState == VncConnState.connecting) || _disposed) return;
    final token = ++_connectToken;
    _reconnectTimer?.cancel();
    client?.disconnect();

    final password = await loadPassword();
    if (_disposed || token != _connectToken) return;

    final isReconnecting = connState == VncConnState.reconnecting;
    if (!isReconnecting) {
      frame?.dispose();
      frame = null;
    }
    busy = true;
    connected = false;
    initialized = false;
    connState = VncConnState.connecting;
    status = 'Conectando a Xvnc...';
    detail = 'Negociando protocolo RFB 3.8 con 127.0.0.1:$port.';
    notifyListeners();

    late final VncClient nextClient;
    nextClient = VncClient(
      host: '127.0.0.1',
      port: port,
      password: password,
      onStatus: (msg) {
        if (_disposed || !identical(client, nextClient)) return;
        detail = msg;
        notifyListeners();
      },
      onFrame: (img) {
        if (!identical(client, nextClient) || _disposed || img == null) {
          img?.dispose();
          return;
        }
        final prev = frame;
        frame = img;
        if (fbWidth == 0) onFirstFrameSize(nextClient.fbWidth, nextClient.fbHeight);
        fbWidth = nextClient.fbWidth;
        fbHeight = nextClient.fbHeight;
        initialized = nextClient.isInitialized;
        notifyListeners();
        if (prev != null) WidgetsBinding.instance.addPostFrameCallback((_) => prev.dispose());
      },
      onDisconnected: () {
        if (identical(client, nextClient) && !_disposed) scheduleReconnect();
      },
    );
    client = nextClient;

    final started = await VncConnectionHelper.ensureDesktopStarted(
      rootfs: rootfs,
      pkg: pkg,
      port: port,
      vncPassword: password,
      isMounted: () => !_disposed && token == _connectToken,
      onProgress: (s, d) {
        status = s;
        detail = d;
        notifyListeners();
      },
    );
    if (_disposed || token != _connectToken) return;

    var ok = false;
    if (started) {
      for (var i = 0; i < 25; i++) {
        ok = await nextClient.connect();
        if (ok || _disposed || token != _connectToken) break;
        await Future.delayed(const Duration(milliseconds: 60));
      }
      var waited = 0;
      while (ok && !_disposed && !nextClient.isInitialized && waited < 40) {
        await Future.delayed(const Duration(milliseconds: 50));
        waited++;
      }
    }
    if (_disposed || token != _connectToken) return;

    final isConnected = ok && nextClient.isInitialized;
    busy = false;
    connected = isConnected;
    initialized = nextClient.isInitialized;
    if (isConnected) {
      reconnectAttempts = 0;
      connState = VncConnState.connected;
      status = 'Escritorio Linux Activo';
      detail = '${nextClient.fbWidth}x${nextClient.fbHeight} — "${nextClient.desktopName}"';
      notifyListeners();
      onConnectedSuccess();
    } else {
      status = ok ? 'Handshake incompleto' : 'VNC no responde';
      detail = ok ? 'Conectado pero ServerInit no recibido.' : 'No se pudo abrir VNC en 127.0.0.1:$port.';
      scheduleReconnect();
    }
  }
}
