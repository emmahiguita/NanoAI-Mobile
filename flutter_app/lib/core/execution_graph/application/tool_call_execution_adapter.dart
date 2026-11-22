import '../domain/nano_execution_event.dart';
import '../domain/nano_execution_types.dart';
import 'nano_execution_bus.dart';

/// Adaptador utilitario para mapear invocaciones de herramientas del motor
/// (ToolCall / AgentToolDispatcher) a eventos del bus de ejecución sin acoplar
/// la lógica interna del agente.
class ToolCallExecutionAdapter {
  const ToolCallExecutionAdapter._();

  /// Determina el subsistema destino de una herramienta según su nombre.
  static NanoNodeType resolveTargetType(String toolName) {
    final lower = toolName.toLowerCase();
    if (lower.startsWith('mcp_') || lower.contains('mcp')) {
      return NanoNodeType.mcp;
    }
    if (lower.contains('shell') || lower.contains('terminal') || lower.contains('pty') || lower.contains('toybox')) {
      return NanoNodeType.terminal;
    }
    if (lower.contains('web') || lower.contains('browser') || lower.contains('http') || lower.contains('url')) {
      return NanoNodeType.browser;
    }
    if (lower.contains('click') || lower.contains('tap') || lower.contains('swipe') || lower.contains('selector') || lower.contains('android') || lower.contains('snapshot')) {
      return NanoNodeType.android;
    }
    if (lower.contains('model') || lower.contains('litert') || lower.contains('generate') || lower.contains('predict')) {
      return NanoNodeType.model;
    }
    return NanoNodeType.automation;
  }

  /// Notifica al bus el inicio de un paso de herramienta.
  static void notifyToolStarted({
    required String executionId,
    required String stepId,
    required String toolName,
    String? parentStepId,
    Map<String, dynamic> metadata = const {},
  }) {
    final target = resolveTargetType(toolName);
    final now = DateTime.now();

    NanoExecutionBus.instance.publish(NanoNodeStartedEvent(
      executionId: executionId,
      timestamp: now,
      nodeId: stepId,
      title: toolName,
      type: target,
      parentStepId: parentStepId,
      metadata: metadata,
    ));

    NanoExecutionBus.instance.publish(NanoSequenceMessageEvent(
      executionId: executionId,
      timestamp: now,
      fromType: NanoNodeType.agent,
      toType: target,
      label: 'Ejecutar $toolName',
      status: NanoNodeStatus.running,
    ));
  }

  /// Notifica al bus la culminación exitosa de un paso.
  static void notifyToolCompleted({
    required String executionId,
    required String stepId,
    String? summary,
    Map<String, dynamic> metadata = const {},
  }) {
    NanoExecutionBus.instance.publish(NanoNodeCompletedEvent(
      executionId: executionId,
      timestamp: DateTime.now(),
      nodeId: stepId,
      summary: summary,
      metadata: metadata,
    ));
  }

  /// Notifica al bus el fallo de una herramienta.
  static void notifyToolFailed({
    required String executionId,
    required String stepId,
    required String error,
    Map<String, dynamic> metadata = const {},
  }) {
    NanoExecutionBus.instance.publish(NanoNodeFailedEvent(
      executionId: executionId,
      timestamp: DateTime.now(),
      nodeId: stepId,
      error: error,
      metadata: metadata,
    ));
  }
}
