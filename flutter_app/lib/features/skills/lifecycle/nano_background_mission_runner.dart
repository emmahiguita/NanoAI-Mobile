// nano_background_mission_runner.dart — Fase 4: misiones periódicas acotadas sin timers duplicados.
// QUÉ HACE: Ejecuta misiones ligeras programadas (ej. vigilancia de lluvia local) reutilizando el
//           [TimeTickScheduler] existente, respetando [NanoResourceBudget] y volviendo a `Hibernate`.
// CÓMO FUNCIONA: Si no hay vigilancia armada, `onMinuteTick` retorna en < 0.01 ms (0% CPU, 0 I/O).
//                Si está activa y venció el enfriamiento adaptativo (30m low-RAM / 15m 64-bit),
//                dispara una única consulta acotada vía [NanoLifecycleEngine.runMission].
// POR QUÉ EXISTE: Cumple Fase 4 sin crear un segundo Timer.periodic ni duplicar HTTP de clima.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'nano_lifecycle_engine.dart';
import 'nano_lifecycle_state.dart';

/// Proveedor único de misiones acotadas en segundo plano (sin timers propios).
final nanoBackgroundMissionRunnerProvider =
    ChangeNotifierProvider<NanoBackgroundMissionRunner>((ref) {
  final runner = NanoBackgroundMissionRunner(
    readEngine: () => ref.read(nanoLifecycleEngineProvider),
  );
  ref.onDispose(runner.dispose);
  return runner;
});

/// Orquestador ligero de ticks periódicos acoplado al [TimeTickScheduler] existente.
class NanoBackgroundMissionRunner extends ChangeNotifier {
  NanoBackgroundMissionRunner({required NanoLifecycleEngine Function() readEngine})
      : _readEngine = readEngine;

  final NanoLifecycleEngine Function() _readEngine;
  bool _rainWatchEnabled = false;
  DateTime? _lastRunAt;
  bool _disposed = false;

  bool get rainWatchEnabled => _rainWatchEnabled;
  DateTime? get lastRunAt => _lastRunAt;

  /// Intervalo adaptativo según RAM: 30 min en gama baja, 15 min en 64-bit.
  Duration get cooldown =>
      NanoResourceBudget.fromDevice().allowLocalLlm
          ? const Duration(minutes: 15)
          : const Duration(minutes: 30);

  /// Activa o desactiva la vigilancia periódica de lluvia (apagada por defecto = 0% CPU).
  void setRainWatchEnabled(bool enabled) {
    if (_disposed || _rainWatchEnabled == enabled) return;
    _rainWatchEnabled = enabled;
    notifyListeners();
  }

  /// Callback invocado por el [TimeTickScheduler] único; cuesta < 0.01 ms cuando está inactivo.
  void onMinuteTick(DateTime now) {
    if (_disposed || !_rainWatchEnabled) return;
    final last = _lastRunAt;
    if (last != null && now.difference(last) < cooldown) return;
    final engine = _readEngine();
    if (engine.isBusy) return;
    _lastRunAt = now;
    unawaited(runLiveWeatherMission(engine, goal: 'Vigilancia lluvia periódica'));
  }

  /// Fuente ÚNICA de consulta climática en vivo para Nano Charm y Fase 4 (sin código duplicado).
  static Future<NanoMissionRecord?> runLiveWeatherMission(
    NanoLifecycleEngine engine, {
    String goal = 'Consulta clima en vivo',
  }) {
    return engine.runMission(
      goal: goal,
      channel: 'weather',
      action: (_) async {
        final coords = await _resolveWeatherCoords();
        final uri = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=${coords.$1}&longitude=${coords.$2}'
          '&current=temperature_2m,precipitation,wind_speed_10m&timezone=auto',
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) return (ok: false, summary: 'HTTP ${res.statusCode}');
        final cur = (jsonDecode(res.body) as Map)['current'] as Map?;
        if (cur == null) return (ok: false, summary: 'Respuesta sin datos actuales');
        final t = cur['temperature_2m'];
        final p = cur['precipitation'];
        final w = cur['wind_speed_10m'];
        return (ok: true, summary: '$t°C · lluvia $p mm · viento $w km/h');
      },
    );
  }

  /// Lee la última ubicación conocida sin pedir permisos en segundo plano (fallback Medellín).
  static Future<(double, double)> _resolveWeatherCoords() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        final pos = await Geolocator.getLastKnownPosition();
        if (pos != null) return (pos.latitude, pos.longitude);
      }
    } catch (_) {}
    return (6.2442, -75.5812);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
