part of 'automation_coordinator_provider.dart';

typedef _RunTaskTool =
    Future<TaskActionResult> Function(
      ToolCall call, {
      String? confirmedActionSignature,
      String? semanticAction,
      String? executionId,
      ExecutionJournalEntry? executionIntent,
    });

/// Adapta acciones de interfaz al dispatcher que comparte el coordinador.
class _AutomationTaskUi {
  const _AutomationTaskUi(this.ref, this.runTaskTool);

  final Ref ref;
  final _RunTaskTool runTaskTool;

  // A15.4: fuentes UI (delegan al dispatcher, que ya tiene governance).
  Future<TaskActionResult> launch(
    String appName, {
    String? confirmedActionSignature,
    String? semanticAction,
  }) async {
    // Destino de sistema primero (Ajustes/Bluetooth/WiFi → open_system
    // allowlisted). "Ve a Ajustes y busca X" NO es launch_app: es un intent
    // oficial de sistema, no una app instalada.
    final known = defaultDeterministicCatalog.forGoal('abre $appName');
    if (known != null &&
        known.steps.length == 1 &&
        known.steps.single.tool == 'open_system') {
      final dest = known.steps.single.destinationArg;
      if (dest == null) {
        return const TaskActionResult(
          status: TaskActionStatus.failed,
          reason: 'destino de sistema sin identificador',
        );
      }
      return runTaskTool(
        ToolCall(tool: 'open_system', args: {'destination': dest}),
        confirmedActionSignature: confirmedActionSignature,
        semanticAction: semanticAction,
      );
    }
    // Resolver nombre de app → packageName real (el dispatcher launch_app
    // espera package, no nombre). Evita "whatsapp" inválido.
    final catalog = ref.read(installedAppCatalogProvider);
    final match = await catalog.findApp(appName);
    // Seguridad: ante AppMatchAmbiguous NO se elige `candidates.first` a
    // ciegas (WhatsApp vs WhatsApp Business). Solo se lanza si la resolución
    // es ÚNICA; la ambigüedad la resuelve Candidate-First (Koog) aguas
    // arriba con evidencia contextual, o se reporta sin lanzar.
    if (match is AppMatchAmbiguous) {
      final labels = match.candidates
          .map((candidate) => candidate.label)
          .toSet()
          .join(', ');
      return TaskActionResult(
        status: TaskActionStatus.failed,
        reason: 'app ambigua: $labels',
      );
    }
    if (match is! AppMatchResolved) {
      return TaskActionResult(
        status: TaskActionStatus.failed,
        reason: 'app "$appName" no encontrada en el catálogo lanzable',
      );
    }
    final pkg = match.app.packageName;
    return runTaskTool(
      ToolCall(tool: 'launch_app', args: {'packageName': pkg}),
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: semanticAction,
    );
  }

  TaskTap get tap =>
      (
        selector, {
        confirmedActionSignature,
        semanticAction,
        executionId,
        executionIntent,
      }) => runTaskTool(
        ToolCall(tool: 'tap', selector: selector),
        confirmedActionSignature: confirmedActionSignature,
        semanticAction: semanticAction,
        executionId: executionId,
        executionIntent: executionIntent,
      );

  TaskWriteText get writeText =>
      (selector, text, {confirmedActionSignature, semanticAction}) =>
          runTaskTool(
            ToolCall(tool: 'write', selector: selector, text: text),
            confirmedActionSignature: confirmedActionSignature,
            semanticAction: semanticAction,
          );

  Future<TaskActionResult> submitInput({
    String expectedPackageName = '',
  }) async {
    final result = await NanoRuntimeApi.instance.agentSubmitFocusedInput(
      expectedPackageName: expectedPackageName,
    );
    if (result == null) {
      return const TaskActionResult(
        status: TaskActionStatus.failed,
        reason: 'canal IME no disponible',
      );
    }
    if (result['ok'] != true) {
      return TaskActionResult(
        status: TaskActionStatus.failed,
        reason: 'submit IME rechazado: ${result['code'] ?? 'UNKNOWN'}',
      );
    }
    return const TaskActionResult(
      status: TaskActionStatus.completedUnverified,
      reason: 'acción Buscar/Ir aceptada por el campo enfocado',
    );
  }

  /// Retrocede mediante el dispatcher que aplica la política de la acción.
  Future<TaskActionResult> back({
    String? confirmedActionSignature,
    String? semanticAction,
  }) => runTaskTool(
    const ToolCall(tool: 'back'),
    confirmedActionSignature: confirmedActionSignature,
    semanticAction: semanticAction,
  );

  // NAV-MAP-04: action-space universal — desplazamiento por dirección.
  Future<TaskActionResult> swipe(String direction) => runTaskTool(
    ToolCall(tool: 'scroll', args: {'direction': direction}),
    semanticAction: 'openConversation',
  );
}
