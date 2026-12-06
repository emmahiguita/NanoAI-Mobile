// chat_resilience_guard.dart — Watchdog anti-congelamiento, circuit-breaker y cascada del Chat.
// QUÉ HACE: Protege cada turno generativo con timeout adaptativo, 1 reintento acotado ante fallos
//           transitorios (red/429/5xx), circuit-breaker por proveedor y decisión de cascada.
// CÓMO FUNCIONA: Usa [NanoResourceBudget] para fijar timeouts seguros por hardware, detecta errores
//                recuperables sin reintentar 401/403 y abre circuito 30 s tras 3 fallos seguidos.
// POR QUÉ EXISTE: Aporta resiliencia tipo Siri/Gemini/ChatGPT sin inflar [ChatSendUseCase] (< 130 líneas).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../skills/lifecycle/nano_lifecycle_state.dart';

/// Guardia singleton de resiliencia para llamadas generativas del Chat.
class ChatResilienceGuard {
  ChatResilienceGuard._();
  static final ChatResilienceGuard instance = ChatResilienceGuard._();

  static const int _tripThreshold = 3;
  static const Duration _cooldown = Duration(seconds: 30);

  final Map<String, int> _consecutiveFails = <String, int>{};
  final Map<String, DateTime> _openUntil = <String, DateTime>{};

  /// Indica si el circuito de [providerKey] está temporalmente abierto por fallos repetidos.
  bool isCircuitOpen(String providerKey) {
    final until = _openUntil[providerKey];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _openUntil.remove(providerKey);
      _consecutiveFails[providerKey] = 0;
      return false;
    }
    return true;
  }

  /// Timeout máximo por intento adaptado al hardware actual (`NanoResourceBudget`).
  Duration get turnTimeout {
    final budget = NanoResourceBudget.fromDevice();
    return budget.allowLocalLlm
        ? const Duration(seconds: 28)
        : const Duration(seconds: 18);
  }

  /// Indica si conviene caer en cascada al modelo local tras fallo de API nube.
  bool canCascadeToLocal(String? modelPath) =>
      NanoResourceBudget.fromDevice().allowLocalLlm &&
      (modelPath?.trim().isNotEmpty ?? false);

  /// Ejecuta [action] bajo watchdog de timeout + 1 reintento transitorio + circuit-breaker.
  Future<T> runWithWatchdog<T>({
    required String providerKey,
    required Future<T> Function() action,
    bool Function()? isCancelled,
  }) async {
    if (isCircuitOpen(providerKey)) {
      throw TimeoutException('Proveedor $providerKey en enfriamiento tras fallos repetidos.');
    }
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (isCancelled?.call() == true) {
        throw TimeoutException('Turno cancelado por el usuario.');
      }
      try {
        final result = await action().timeout(turnTimeout);
        _recordSuccess(providerKey);
        return result;
      } catch (e) {
        lastError = e;
        final retryable = attempt == 0 && _isTransient(e) && isCancelled?.call() != true;
        if (retryable) {
          debugPrint('[ChatResilience] Reintento rápido en $providerKey tras: $e');
          await Future<void>.delayed(const Duration(milliseconds: 900));
          continue;
        }
        _recordFailure(providerKey);
        rethrow;
      }
    }
    throw lastError ?? StateError('Error desconocido en $providerKey');
  }

  /// Clasifica fallos de red/cuota temporal que admiten reintento o cascada automática.
  static bool isRecoverableError(Object error) => _isTransient(error);

  static bool _isTransient(Object error) {
    if (error is TimeoutException || error is SocketException) return true;
    final msg = error.toString().toLowerCase();
    if (msg.contains('401') || msg.contains('403') || msg.contains('invalid api key')) {
      return false;
    }
    return msg.contains('timeout') ||
        msg.contains('socket') ||
        msg.contains('connection') ||
        msg.contains('429') ||
        msg.contains('502') ||
        msg.contains('503') ||
        msg.contains('504') ||
        msg.contains('network');
  }

  void _recordSuccess(String key) {
    _consecutiveFails[key] = 0;
    _openUntil.remove(key);
  }

  void _recordFailure(String key) {
    final fails = (_consecutiveFails[key] ?? 0) + 1;
    _consecutiveFails[key] = fails;
    if (fails >= _tripThreshold) {
      _openUntil[key] = DateTime.now().add(_cooldown);
      debugPrint('[ChatResilience] Circuito abierto 30s para $key ($fails fallos)');
    }
  }
}
