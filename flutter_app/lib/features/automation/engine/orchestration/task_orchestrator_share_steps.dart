part of 'task_orchestrator.dart';

/// QUÉ HACE: Pasos de captura visible de pantalla (`readScreen`) y compartir (`shareContent`).
///
/// CÓMO FUNCIONA:
/// - `_readScreen` lee el texto visible en la ventana activa mediante `_readVisibleText`
///   y lo encapsula en un [TextValue] tipado para pasos posteriores.
/// - `_shareContentStep` toma texto, URL o archivo desde `inputBindings`
///   y abre el selector de compartir nativo (`SharePlus.instance.share`).
///
/// POR QUÉ:
/// - Completa el flujo multi-app (App A -> Leer -> Compartir en App B) manteniendo
///   `task_orchestrator_data_steps.dart` por debajo de 200 líneas (< 65 líneas).
extension _TaskOrchestratorShareSteps on TaskOrchestrator {
  Future<TaskStepResult> _readScreen() async {
    final reader = _readVisibleText;
    if (reader == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'lector de pantalla visible no disponible',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final text = (await reader())?.trim() ?? '';
    if (text.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin texto visible en pantalla',
      );
    }
    return TaskStepResult(
      status: TaskStepStatus.completed,
      reason: 'texto visible capturado de pantalla',
      output: TextValue(text),
    );
  }

  Future<TaskStepResult> _shareContentStep(
    TaskStep step,
    Map<TaskValueId, TaskValue> values,
  ) async {
    final binding =
        step.inputBindings['text'] ??
        step.inputBindings['url'] ??
        step.inputBindings['content'];
    final boundValue = binding == null ? null : values[binding.source];
    if (boundValue is FilePathValue && boundValue.path.trim().isNotEmpty) {
      final path = boundValue.path.trim();
      await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
      return TaskStepResult(
        status: TaskStepStatus.completed,
        reason: 'archivo enviado al selector de compartir',
        output: FilePathValue(path),
      );
    }
    final payload = switch (boundValue) {
      TextValue(:final text) => text.trim(),
      UrlValue(:final url) => url.trim(),
      _ => '',
    };
    if (payload.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin contenido tipado para compartir',
        failureKind: TaskFailureKind.terminal,
      );
    }
    await SharePlus.instance.share(ShareParams(text: payload));
    return TaskStepResult(
      status: TaskStepStatus.completed,
      reason: 'contenido enviado al selector de compartir',
      output: TextValue(payload),
    );
  }
}
