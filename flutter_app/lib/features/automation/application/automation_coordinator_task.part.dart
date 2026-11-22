part of 'automation_coordinator_provider.dart';

/// Construye el orquestador con el mismo observador y ejecutor gobernado.
TaskOrchestrator _buildTaskOrchestrator(
  Ref ref,
  Future<ScreenGraph?> Function() currentGraph,
  _RunTaskTool runTaskTool,
) {
  final ui = _AutomationTaskUi(ref, runTaskTool);

  return TaskOrchestrator(
    listNotifications: () => NanoRuntimeApi.instance.listActiveNotifications(),
    openUrl: (url, {confirmedActionSignature, semanticAction}) => runTaskTool(
      ToolCall(tool: 'open_url', text: url),
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: semanticAction,
    ),
    writeFile: (path, content, {confirmedActionSignature, semanticAction}) =>
        runTaskTool(
          ToolCall(
            tool: 'linux.writeFile',
            text: path,
            args: {'content': content},
          ),
          confirmedActionSignature: confirmedActionSignature,
          semanticAction: semanticAction,
        ),
    launchApp: ui.launch,
    tap: ui.tap,
    writeText: ui.writeText,
    submitInput: ui.submitInput,
    back: ui.back,
    swipe: ui.swipe,
    resolveAppPackage: (appReference) async {
      final match = await ref
          .read(installedAppCatalogProvider)
          .findApp(appReference);
      return match is AppMatchResolved ? match.app.packageName : null;
    },
    currentSituationSource: ref.watch(currentSituationSourceProvider),
    // La navegación orientada a objetivos puede escalar percepción cuando
    // el árbol estructural no basta. La evidencia OCR/Vision nunca se toca
    // directamente: TaskOrchestrator debe re-ligarla a un único control
    // accesible actual antes de producir una acción.
    targetPerception: (concept, packageName) => ref
        .read(perceptionMuxProvider)
        .perceive(
          PerceptionRequest(
            targetConcept: concept,
            packageName: packageName,
            minimumConfidence: 0.72,
          ),
          budget: const PerceptionBudget(
            maxAccessibilityReads: 1,
            maxOcrCalls: 1,
            maxVisionCalls: 1,
            maxFullScreenVisionCalls: 1,
          ),
          policy: const ObservationPolicy(
            allowMemory: true,
            allowAccessibility: true,
            allowOcr: true,
            allowVision: true,
            allowFullScreenVision: true,
            minimumConfidence: 0.72,
          ),
        ),
    memorySource: () => ref.read(objectMemoryProvider),
    // AUT-MEM-01: memoria de transiciones verificadas (instancia única).
    memory: ref.watch(verifiedTransitionMemoryProvider),
    // T2.0 — resolución grounded de superficies UI desde el snapshot real
    // (Accessibility → ScreenGraph). Sin superficie → null (el paso reporta
    // needsMoreEvidence, no inventa selector).
    resolveInputSurface: () async {
      final g = await currentGraph();
      if (g == null) return null;
      return const InputSurfaceResolver().resolve(g)?.selector;
    },
    resolveInputSurfaceFor: (kind) async {
      final g = await currentGraph();
      if (g == null) return null;
      final inputKind = switch (kind) {
        'message' => InputSurfaceKind.message,
        'search' => InputSurfaceKind.search,
        _ => InputSurfaceKind.any,
      };
      return const InputSurfaceResolver().resolve(g, kind: inputKind)?.selector;
    },
    resolveActionSurface: (kind) async {
      final g = await currentGraph();
      if (g == null) return null;
      final surface = const ActionSurfaceResolver().resolve(g, kind: kind);
      if (surface == null && kDebugMode) {
        final candidates = g.objects
            .where((object) {
              final evidence =
                  '${object.label} ${object.text} ${object.description} '
                          '${object.resourceId}'
                      .toLowerCase();
              return evidence.contains('search') ||
                  evidence.contains('buscar') ||
                  evidence.contains('busca');
            })
            .map(
              (object) =>
                  '${object.role.name}|click=${object.clickable}|'
                  'enabled=${object.enabled}|id=${object.resourceId}|'
                  'text=${object.text}|desc=${object.description}',
            );
        debugPrint(
          '[automation-surface] unresolved kind=$kind '
          'package=${g.package} truncated=${g.truncated} '
          'objects=${g.objects.length} candidates=${candidates.join(' || ')}',
        );
      }
      return surface?.selector;
    },
    // T2.9-select — resolución grounded de un resultado observado
    // (ordinal/texto) desde el ScreenGraph real, nunca coordenadas.
    resolveResult: (target) async {
      final g = await currentGraph();
      if (g == null) return null;
      return const SearchResultResolver().resolve(g, target);
    },
    // T2.9-verify — fingerprint de texto visible (PRE/POST) y conteo de
    // resultados, para verificar submit/selección observando el estado real.
    readVisibleText: () async {
      final g = await currentGraph();
      if (g == null) return null;
      return g.objects
          .where((o) => o.visible && o.text.isNotEmpty)
          .map((o) => o.text)
          .join(' | ');
    },
    detectSearchResults: () async {
      final g = await currentGraph();
      if (g == null) return null;
      return const SearchResultResolver().resolveResults(g).length;
    },
    // GAP-06: steps linux.* en planes multi-paso → dispatcher con ToolCall
    // tipado. command = ejecutable o path; arguments = args estructurados.
    linuxRun:
        (command, arguments, {cwd, confirmedActionSignature, semanticAction}) {
          final Map<String, Object?> args = {'command': command};
          if (arguments.isNotEmpty) args['arguments'] = arguments;
          if (cwd != null) args['cwd'] = cwd;
          return runTaskTool(
            ToolCall(tool: semanticAction ?? 'linux.run', args: args),
            confirmedActionSignature: confirmedActionSignature,
            semanticAction: semanticAction,
          );
        },
    commitGuard: CommitGuard(observe: currentGraph),
    journal: ref.watch(executionJournalProvider),
    // SKILL-01 — trazas verificadas → drafts de skills (best-effort: el
    // collector nunca interfiere con la ejecución de la tarea).
    onVerifiedStep: (entry) {
      try {
        ref.read(skillCollectorProvider).collectEntry(entry);
      } on Object catch (error) {
        debugPrint('[skills] recolección de draft falló: $error');
      }
    },
  );
}
