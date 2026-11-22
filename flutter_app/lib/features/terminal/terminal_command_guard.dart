/// QUÉ HACE: Aplica verificación previa y tiempo límite (watchdog) a comandos de terminal.
///
/// CÓMO FUNCIONA:
/// 1. Rechaza o advierte sobre comandos que intentan borrar archivos internos del sistema de Nano.
/// 2. Asigna un timeout por defecto de 30 segundos a comandos no-interactivos para evitar bloqueos.
///
/// POR QUÉ:
/// Protege la estabilidad del proceso y la persistencia de bases de datos locales (< 60 líneas).
library;

import 'dart:async';
import '../../core/utils/security_utils.dart';

abstract final class TerminalCommandGuard {
  static const Duration defaultWatchdogDuration = Duration(seconds: 30);

  /// Valida la seguridad previa del comando antes de despacharlo.
  static void validateCommand(String rawCommand) {
    SecurityUtils.sanitizeCommand(rawCommand);
    if (SecurityUtils.isDangerousAppCommand(rawCommand)) {
      throw ArgumentError(
        'Comando bloqueado por seguridad: intento de borrado sobre datos de Nano.',
      );
    }
  }

  /// Ejecuta una tarea asíncrona de comando asegurando que no exceda el tiempo límite.
  static Future<T> withWatchdog<T>(
    Future<T> Function() execution, {
    Duration duration = defaultWatchdogDuration,
    FutureOr<T> Function()? onTimeout,
  }) {
    return execution().timeout(
      duration,
      onTimeout: () {
        if (onTimeout != null) return onTimeout();
        throw TimeoutException('Comando excedió el tiempo límite de $duration');
      },
    );
  }
}
