import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../performance/nano_device_performance_tier.dart';
import '../nano_runtime_api.dart';
import 'gemini_live_client.dart';
import 'voice_system_bridge.dart';

/// Perfil de compresión y cadencia según el tipo de red activa.
class _VisionProfile {
  const _VisionProfile({
    required this.transport,
    required this.maxWidth,
    required this.quality,
    required this.interval,
  });

  final String transport;
  final int maxWidth;
  final int quality;
  final Duration interval;
}

/// Streamer de visión de pantalla en tiempo real con compresión adaptativa para Gemini Live.
///
/// QUÉ HACE: captura frames JPEG livianos de la pantalla actual y los inyecta en
/// `GeminiLiveClient.sendImageFrame` mientras el usuario tiene la visión activa.
/// CÓMO FUNCIONA: consulta el transporte de red (`wifi` vs `cellular`) para adaptar
/// resolución, calidad JPEG e intervalo (Wi-Fi 640px/64%/1.4s; Celular 420px/46%/2.4s),
/// aplica deduplicación ligera por firma de bytes y tolera apps con `FLAG_SECURE`.
/// POR QUÉ EXISTE: mantiene latencia < 1s y protege batería y datos móviles en cualquier app.
class LiveScreenVisionStreamer {
  LiveScreenVisionStreamer({required GeminiLiveClient client}) : _client = client;

  final GeminiLiveClient _client;
  final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static const _wifiHighProfile = _VisionProfile(
    transport: 'wifi',
    maxWidth: 768,
    quality: 70,
    interval: Duration(milliseconds: 1300),
  );
  static const _wifiLowRamProfile = _VisionProfile(
    transport: 'wifi',
    maxWidth: 540,
    quality: 58,
    interval: Duration(milliseconds: 1700),
  );
  static const _cellularProfile = _VisionProfile(
    transport: 'cellular',
    maxWidth: 480,
    quality: 52,
    interval: Duration(milliseconds: 2200),
  );
  static const _defaultProfile = _VisionProfile(
    transport: 'other',
    maxWidth: 576,
    quality: 60,
    interval: Duration(milliseconds: 1800),
  );

  _VisionProfile _profile = _defaultProfile;
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;
  int? _lastSignature;
  String? _lastPackage;
  bool _secureNotified = false;
  int _nullCaptures = 0;
  int _framesSent = 0;
  int _ticksSinceNetCheck = 0;

  bool get isActive => active.value;
  int get framesSent => _framesSent;
  String get activeTransport => _profile.transport;

  /// Enciende el streaming de pantalla adaptando primero el perfil a la red actual.
  Future<bool> start() async {
    if (_disposed || !_client.isConnected) return false;
    if (active.value) return true;
    active.value = true;
    _lastSignature = null;
    _ticksSinceNetCheck = 0;
    await _refreshNetworkProfile(restartTimer: false);
    await _captureAndPush();
    if (_disposed || !active.value) return false;
    _scheduleTimer();
    return true;
  }

  /// Detiene la captura periódica de inmediato y limpia el temporizador.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _lastSignature = null;
    if (!_disposed && active.value) active.value = false;
  }

  void _scheduleTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_profile.interval, (_) {
      unawaited(_onTick());
    });
  }

  Future<void> _onTick() async {
    if (_disposed || !active.value) return;
    _ticksSinceNetCheck++;
    if (_ticksSinceNetCheck >= 15) {
      _ticksSinceNetCheck = 0;
      await _refreshNetworkProfile(restartTimer: true);
    }
    await _captureAndPush();
  }

  Future<void> _refreshNetworkProfile({required bool restartTimer}) async {
    final transport = await VoiceSystemBridge.getNetworkTransport();
    final lowRam = NanoDevicePerformanceTier.instance.isLowRam;
    final next = switch (transport) {
      'wifi' => lowRam ? _wifiLowRamProfile : _wifiHighProfile,
      'cellular' => _cellularProfile,
      _ => _defaultProfile,
    };
    if (next.transport != _profile.transport) {
      _profile = next;
      debugPrint(
        '[live_vision] perfil=${next.transport} (${next.maxWidth}px q=${next.quality} ${next.interval.inMilliseconds}ms)',
      );
      if (restartTimer && active.value && !_disposed) _scheduleTimer();
    }
  }

  Future<void> _captureAndPush() async {
    if (_disposed || _busy || !active.value || !_client.isConnected) return;
    _busy = true;
    try {
      final jpeg = await VoiceSystemBridge.captureScreenJpeg(
        maxWidth: _profile.maxWidth,
        quality: _profile.quality,
      );
      if (_disposed || !active.value) return;
      if (jpeg == null || jpeg.isEmpty) {
        _nullCaptures++;
        if (_nullCaptures >= 2 && !_secureNotified) {
          _secureNotified = true;
          _client.sendTextPrompt(
            '[Sistema: la captura de pantalla actual está protegida por Android (FLAG_SECURE) o Accesibilidad no disponible; no asumas contenido del frame anterior.]',
          );
        }
        return;
      }
      _nullCaptures = 0;
      _secureNotified = false;
      final sig = _quickSignature(jpeg);
      if (_lastSignature == sig) return;
      _lastSignature = sig;
      _client.sendImageFrame(jpeg);
      _framesSent++;
      unawaited(_pushCompactAccessibilityContext());
    } finally {
      _busy = false;
    }
  }

  /// Refuerza el frame JPEG con el paquete activo y textos clave al cambiar de app.
  Future<void> _pushCompactAccessibilityContext() async {
    try {
      final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
      if (_disposed || !active.value || snap == null) return;
      final pkg = '${snap['package'] ?? ''}'.trim();
      if (pkg.isEmpty || pkg == _lastPackage) return;
      _lastPackage = pkg;
      final rawNodes = snap['nodes'];
      final labels = <String>[];
      if (rawNodes is List) {
        for (final n in rawNodes) {
          if (n is! Map || n['password'] == true || n['visible'] == false) continue;
          final txt = '${n['text'] ?? n['desc'] ?? ''}'.trim();
          if (txt.isEmpty || labels.contains(txt)) continue;
          labels.add(txt.length > 48 ? '${txt.substring(0, 45)}...' : txt);
          if (labels.length == 8) break;
        }
      }
      if (labels.isNotEmpty) {
        _client.sendTextPrompt(
          '[Contexto accesible de pantalla: app=$pkg | visibles: ${labels.join(' · ')}]',
        );
      }
    } catch (_) {}
  }

  /// Firma rápida O(1) (longitud + 24 bytes muestreados) para evitar frames duplicados.
  int _quickSignature(Uint8List bytes) {
    var hash = bytes.length * 31;
    final step = (bytes.length ~/ 24).clamp(1, bytes.length);
    for (var i = 0; i < bytes.length; i += step) {
      hash = (hash * 37 + bytes[i]) & 0x7fffffff;
    }
    return hash;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
    active.dispose();
  }
}
