import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'llm_engine_client.dart';
import 'runtime_engine.dart';

/// Telemetría REAL del runtime, polleada de forma independiente.
///
/// - QUÉ HACE: Consulta `GET /api/status` (localhost) cada 5 s solo cuando el
///   motor está activo Y la app está en primer plano (`resumed`).
/// - CÓMO SE CONECTA: Escucha [runtimeEngineProvider] y [WidgetsBindingObserver].
/// - POR QUÉ: Evita despertar CPU y sockets loopback cada 5 s en segundo plano,
///   reduciendo consumo de batería y calentamiento sin perder métricas en vivo.
class RuntimeTelemetryNotifier extends StateNotifier<RuntimeStatus?>
    with WidgetsBindingObserver {
  final Ref _ref;
  Timer? _timer;
  bool _foreground = true;
  bool _engineLive = false;

  /// Poll menos agresivo que el dashboard: la telemetría cambia despacio
  /// (fault_rate/PSS/thrashing no oscilan a nivel de segundos).
  static const Duration interval = Duration(seconds: 5);

  RuntimeTelemetryNotifier(this._ref) : super(null) {
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _ref.listen<EngineStatus>(runtimeEngineProvider, (_, next) {
      _onEngineChanged(next);
    });
    _onEngineChanged(_ref.read(runtimeEngineProvider));
  }

  /// Pausa el sondeo HTTP al pasar a segundo plano y lo reanuda al volver.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _foreground) return;
    _foreground = active;
    _syncPolling();
  }

  void _onEngineChanged(EngineStatus engine) {
    _engineLive = engine.isLive;
    if (!_engineLive) state = null;
    _syncPolling();
  }

  /// Activa el Timer únicamente cuando motor y primer plano coinciden.
  void _syncPolling() {
    if (_engineLive && _foreground) {
      if (_timer == null) {
        _poll();
        _timer = Timer.periodic(interval, (_) => _poll());
      }
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _poll() async {
    try {
      final status = await _ref
          .read(runtimeEngineProvider.notifier)
          .client
          .getStatus();
      if (mounted) state = status;
    } catch (error) {
      // Traza acotada en modo debug; se mantiene el último snapshot hasta que
      // EngineStatus marque idle/failed (que limpia state a null).
      debugPrint('[RuntimeTelemetry] poll skipped: $error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

final runtimeTelemetryProvider =
    StateNotifierProvider<RuntimeTelemetryNotifier, RuntimeStatus?>(
      (ref) => RuntimeTelemetryNotifier(ref),
    );
