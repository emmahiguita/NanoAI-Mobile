/// Mapeador de estados terminales para el despacho de reglas de automatizacin.
///
/// Este componente aplica el principio de Responsabilidad nica (SRP) de SOLID:
/// su nica funcin es consolidar la lista de resultados de despacho de un evento
/// en un nico estado terminal representativo y extraer la razn correspondiente.
///
/// Niveles de certeza (de mayor a menor garanta):
/// 1. `replyVerified`: Envo confirmado con evidencia de entrega.
/// 2. `replyDispatched`: Envo despachado sin confirmacin de recepcin an.
/// 3. `outcomeUnknown`: Despacho incierto (falla de red o respuesta demorada).
/// 4. `failed`: Error explcito durante la ejecucin de la regla.
/// 5. `notified`: Notificacin local disparada en el sistema.
/// 6. `drafted`: Borrador redactado para revisin manual del usuario.
/// 7. `ignored`: Ninguna accin ejecutada o evento filtrado deliberadamente.
library;

import 'event_dedupe_store.dart' show DedupeEventState;
import 'rule_dispatch_result.dart';

/// Clase utilitaria pura encargada de mapear resultados mltiples a un estado terminal.
class RuleDispatchTerminalMapper {
  const RuleDispatchTerminalMapper._();

  /// Determina el estado terminal global a partir de una lista de resultados.
  ///
  /// Evala las prioridades de los estados para evitar sobreescribir un xito
  /// verificado con fallos secundarios de otras reglas concurrentes.
  static DedupeEventState calculateTerminalState(List<RuleDispatchResult> results) {
    // 1. Verificacin ms fuerte: la respuesta se confirm en el canal.
    if (results.any((r) => r.outcome == RuleOutcome.replyVerified)) {
      return DedupeEventState.replyVerified;
    }
    // 2. Despachado al canal pero sin confirmacin an.
    if (results.any((r) => r.outcome == RuleOutcome.replyDispatchedUnverified)) {
      return DedupeEventState.replyDispatched;
    }
    // 3. Resultado incierto: estado indeterminado.
    if (results.any((r) => r.outcome == RuleOutcome.outcomeUnknown)) {
      return DedupeEventState.outcomeUnknown;
    }
    // 4. Falla explcita en el despacho de alguna accin.
    if (results.any((r) => r.outcome == RuleOutcome.failed)) {
      return DedupeEventState.failed;
    }
    // 5. Notificacin mostrada en el dispositivo.
    if (results.any((r) => r.outcome == RuleOutcome.notified)) {
      return DedupeEventState.notified;
    }
    // 6. Borrador generado en la bandeja de entrada.
    if (results.any((r) => r.outcome == RuleOutcome.drafted)) {
      return DedupeEventState.drafted;
    }
    // 7. Por defecto: el evento fue ignorado (sin accin requerida).
    return DedupeEventState.ignored;
  }

  /// Obtiene la primera razn descriptiva no vaca registrada en los resultados.
  ///
  /// Proporciona trazabilidad para la bitcora y depuracin del ciclo de vida.
  static String calculateTerminalReason(List<RuleDispatchResult> results) {
    for (final r in results) {
      if (r.reason.isNotEmpty) return r.reason;
    }
    return '';
  }
}
