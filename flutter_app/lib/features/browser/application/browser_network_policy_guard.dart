// browser_network_policy_guard.dart — Guardia automática de red medida / datos móviles.
//
// QUÉ HACE:
// Escucha en tiempo real si Android está en datos móviles o red medida (`isMetered`) y expone
// `browserNetworkPolicyProvider` + `currentMetered` para activar Ahorro de Datos sin UI extra.
//
// CÓMO FUNCIONA:
// Consulta `com.nanoai/network_metered`, se suscribe a `com.nanoai/network_metered_events` y
// sincroniza los WebViews abiertos vía `browserThermalGuardProvider.notifier.enforcePolicy()`.
//
// POR QUÉ EXISTE:
// Protege el paquete de datos automáticamente al salir de Wi-Fi sin alterar preferencias manuales (< 120 líneas).
library;

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/nano_http_client.dart';
import 'browser_thermal_guard.dart';

class BrowserNetworkPolicyState {
  const BrowserNetworkPolicyState({
    this.isMetered = false,
    this.isCellular = false,
    this.isWifi = false,
    this.online = true,
    this.epoch = 0,
  });

  final bool isMetered;
  final bool isCellular;
  final bool isWifi;
  final bool online;
  final int epoch;

  BrowserNetworkPolicyState copyWith({
    bool? isMetered,
    bool? isCellular,
    bool? isWifi,
    bool? online,
    int? epoch,
  }) => BrowserNetworkPolicyState(
    isMetered: isMetered ?? this.isMetered,
    isCellular: isCellular ?? this.isCellular,
    isWifi: isWifi ?? this.isWifi,
    online: online ?? this.online,
    epoch: epoch ?? this.epoch,
  );
}

class BrowserNetworkPolicyGuard extends StateNotifier<BrowserNetworkPolicyState> {
  static const _method = MethodChannel('com.nanoai/network_metered');
  static const _events = EventChannel('com.nanoai/network_metered_events');
  static bool currentMetered = false;
  static bool _lastWifiLowLatency = false;

  /// Activa o libera el WifiLock de baja latencia en Android (idempotente).
  static Future<void> setWifiLowLatency(bool enabled) async {
    if (_lastWifiLowLatency == enabled) return;
    _lastWifiLowLatency = enabled;
    try {
      await _method.invokeMethod<bool>('setWifiLowLatency', {'enabled': enabled});
    } catch (_) {}
  }

  final Ref _ref;
  StreamSubscription<dynamic>? _sub;
  bool _disposed = false;

  BrowserNetworkPolicyGuard(this._ref) : super(const BrowserNetworkPolicyState()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final raw = await _method.invokeMapMethod<dynamic, dynamic>('getNetworkPolicy');
      if (!_disposed && raw != null) _apply(raw, syncWebViews: false);
    } catch (_) {}
    if (_disposed) return;
    try {
      _sub = _events.receiveBroadcastStream().listen(
        (ev) {
          if (!_disposed && ev is Map) _apply(ev, syncWebViews: true);
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _apply(Map<dynamic, dynamic> raw, {required bool syncWebViews}) {
    final nextMetered = raw['isMetered'] == true;
    final nextCellular = raw['isCellular'] == true;
    final nextWifi = raw['isWifi'] == true;
    final nextOnline = raw['online'] != false;
    final nextEpoch = (raw['epoch'] as num?)?.toInt() ?? state.epoch;
    final reconnected = nextOnline && nextEpoch != state.epoch;
    if (nextMetered == state.isMetered &&
        nextCellular == state.isCellular &&
        nextWifi == state.isWifi &&
        nextOnline == state.online &&
        !reconnected) {
      return;
    }
    currentMetered = nextMetered;
    state = state.copyWith(
      isMetered: nextMetered,
      isCellular: nextCellular,
      isWifi: nextWifi,
      online: nextOnline,
      epoch: nextEpoch,
    );
    if (reconnected) NanoHttpClient.reset();
    if (syncWebViews || reconnected) {
      unawaited(_ref.read(browserThermalGuardProvider.notifier).enforcePolicy());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _sub = null;
    super.dispose();
  }
}

final browserNetworkPolicyProvider =
    StateNotifierProvider<BrowserNetworkPolicyGuard, BrowserNetworkPolicyState>(
  (ref) => BrowserNetworkPolicyGuard(ref),
);
