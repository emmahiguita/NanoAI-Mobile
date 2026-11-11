/// NanoAgentExecutor — ejecución segura de acciones UI sobre el canal
/// `com.nanoai/agent`.
///
/// Invariantes (filosofía Playwright):
/// 1. NUNCA gesto sin resolve — snapshot fresco antes de cada acción.
/// 2. Ambigüedad o notFound abortan con [AgentErrorCode] tipado.
/// 3. Antes del gesto: actionability + espera de settle + re-resolución con
///    [StabilityChecker] (el UI pudo moverse — rebind ColorOS, animaciones).
/// 4. Click nativo ligado a la identidad del nodo resuelto. El fallback de
///    coordenadas vive en Kotlin y sólo ocurre tras reidentificación única.
/// 5. El canal puede morir (cached-kill ColorOS): [snapshot] reintenta
///    3 × 250ms y degrada a error tipado, nunca excepción.
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../perception/actionability_engine.dart';
import 'agent_result.dart';
import 'event_driven_waiter.dart';
import '../perception/nano_selector.dart';
import '../perception/nano_snapshot.dart';
import '../perception/selector_engine.dart';

part 'agent_executor_tap.part.dart';
part 'agent_executor_text.part.dart';

/// Contrato mínimo del ejecutor (DIP): lo que [AgentLoop] necesita.
/// [NanoAgentExecutor] lo implementa; los tests usan fakes.
abstract interface class AgentExecutor {
  Future<NanoSnapshot?> snapshot();

  /// RESOLVE del ciclo OBSERVE→RESOLVE→ACT→VERIFY: resuelve [selector]
  /// contra el snapshot fresco con [ResolveOutcome] tipado.
  Future<ResolveOutcome> resolve(NanoSelector selector);

  Future<AgentExecutionResult> tap(NanoSelector selector);
  Future<AgentExecutionResult> setText(NanoSelector selector, String text);
}

/// Usa una observación del mismo paso. La escritura nativa vuelve a validar el editor.
abstract interface class SnapshotTextExecutor implements AgentExecutor {
  Future<AgentExecutionResult> setTextFromSnapshot(
    NanoSelector selector,
    String text,
    NanoSnapshot? snapshot,
  );
}

/// Ejecutor de alto nivel. Puro en su lógica (motores inyectables) — el único
/// punto de contacto con el canal es [NanoRuntimeApi].
class NanoAgentExecutor implements SnapshotTextExecutor {
  NanoAgentExecutor({
    NanoRuntimeApi? api,
    NanoSelectorEngine? engine,
    StabilityChecker? stability,
  }) : _api = api ?? NanoRuntimeApi.instance,
       _engine = engine ?? NanoSelectorEngine(),
       _stability = stability ?? const StabilityChecker();

  final NanoRuntimeApi _api;
  final NanoSelectorEngine _engine;
  final StabilityChecker _stability;

  /// Intentos de snapshot antes de rendirse (rebind ColorOS ~100-500ms).
  int get snapshotMaxAttempts => 3;

  Duration get snapshotRetryDelay => const Duration(milliseconds: 250);

  // ── Snapshot ──────────────────────────────────────────────────────────────

  /// Snapshot con retry de rebind. null = canal muerto (servicio off o error
  /// de plataforma); snapshot con [NanoSnapshot.isEmpty] = canal vivo pero
  /// sin ventana activa (rebind largo).
  @override
  Future<NanoSnapshot?> snapshot() async {
    Map<dynamic, dynamic>? lastRaw;
    for (var attempt = 1; attempt <= snapshotMaxAttempts; attempt++) {
      lastRaw = await _api.agentDumpSnapshot();
      if (lastRaw != null) {
        final snap = NanoSnapshot.fromRaw(lastRaw);
        if (!snap.isEmpty) return snap;
      }
      if (attempt < snapshotMaxAttempts) {
        await Future<void>.delayed(snapshotRetryDelay);
      }
    }
    return lastRaw != null ? NanoSnapshot.fromRaw(lastRaw) : null;
  }

  /// Resuelve sin ejecutar nada — el reporte de la consola en Settings.
  /// Resuelve [selector] contra el snapshot fresco (RESOLVE del ciclo).
  @override
  Future<ResolveOutcome> resolve(NanoSelector selector) async {
    final snap = await snapshot();
    if (snap == null) {
      return ResolveOutcome(
        status: ResolveStatus.serviceOff,
        candidates: const [],
        reason:
            'Accesibilidad apagada o canal sin respuesta '
            '($snapshotMaxAttempts reintentos).',
      );
    }
    if (snap.isEmpty) {
      return const ResolveOutcome(
        status: ResolveStatus.serviceOff,
        candidates: [],
        reason:
            'Sin ventana activa: snapshot vacío (rebind ColorOS en '
            'curso).',
      );
    }
    return _engine.resolve(selector, snap);
  }

  /// Obtiene una lectura fresca para un toque solicitado directamente.
  @override
  Future<AgentExecutionResult> tap(NanoSelector selector) async =>
      _tapWithSnapshot(selector, await snapshot());

  /// Escribe una vez tras observar y resolver el editor.
  @override
  Future<AgentExecutionResult> setText(
    NanoSelector selector,
    String text,
  ) async => setTextFromSnapshot(selector, text, await snapshot());

  /// Reutiliza la lectura del paso y mantiene la comprobación nativa del destino.
  @override
  Future<AgentExecutionResult> setTextFromSnapshot(
    NanoSelector selector,
    String text,
    NanoSnapshot? snapshot,
  ) => _writeWithSnapshot(selector, text, snapshot);

  /// Mapea un resolve no-ok a su [AgentExecutionResult.failure].
  AgentExecutionResult _statusFailure(ResolveOutcome resolve) {
    final code = switch (resolve.status) {
      ResolveStatus.ambiguous => AgentErrorCode.ambiguousTarget,
      ResolveStatus.notFound => AgentErrorCode.notFound,
      ResolveStatus.incompleteSnapshot => AgentErrorCode.incompleteSnapshot,
      ResolveStatus.resolved ||
      ResolveStatus.serviceOff => AgentErrorCode.serviceOff,
    };
    return AgentExecutionResult.failure(
      errorCode: code,
      reason: resolve.reason,
      resolve: resolve,
    );
  }
}
