import 'dart:convert';

import '../../mcp/mcp_client_port.dart';
import '../../mcp/mcp_connection_registry.dart';
import '../../mcp/mcp_execution_telemetry.dart';
import '../../mcp/mcp_schema_auto_healer.dart';
import '../../mcp/mcp_tool.dart';
import '../../mcp/mcp_tool_projection.dart';
import '../../mcp/mcp_tool_resolver.dart';
import '../../voice/execution_cancellation.dart';
import '../tool_call.dart';
import '../tool_outcome.dart';
import 'mcp_command_list_formatter.dart';
import 'mcp_manifest_pin_guard.dart';
import '../tool_execution_report.dart';
import '../../mcp/mcp_schema_validator.dart';
import '../../mcp/mcp_result_presenter.dart';
part 'mcp_human_command.dart';

/// Manejador de herramientas y comandos MCP (Model Context Protocol).
/// Cumple SRP: descubrimiento, auto-curación de esquemas, pinning y ejecución MCP.
class McpToolHandler {
  final McpConnectionRegistry? _mcpConnectionRegistry;
  final McpExecutionTelemetryBus? _telemetryBus;

  const McpToolHandler({
    McpConnectionRegistry? mcpConnectionRegistry,
    McpExecutionTelemetryBus? telemetryBus,
  }) : _mcpConnectionRegistry = mcpConnectionRegistry,
       _telemetryBus = telemetryBus;

  Future<String> handleMcpCommand(
    String rest, {
    required Future<ToolOutcome> Function(
      ToolCall call, {
      bool humanInitiated,
      String? executionId,
      ExecutionCancellationToken? cancellation,
    })
    runGuarded,
    String? executionId,
    ExecutionCancellationToken? cancellation,
  }) => _handleMcpCommand(
    rest,
    runGuarded: runGuarded,
    executionId: executionId,
    cancellation: cancellation,
  );

  final McpToolResolver _resolver = const McpToolResolver();

  Future<McpRemoteTool?> resolveRemoteTool(
    McpConnectionRegistry registry,
    String requested,
  ) => _resolver.resolve(registry, requested);

  /// API legacy: devuelve texto; el dispatcher nuevo consume executeReport.
  Future<String> executeMcpTool(ToolCall call) async =>
      (await executeReport(call)).feedback;

  /// Valida identidad, auto-curación, JSON Schema y pinning antes del efecto físico.
  Future<ToolExecutionReport> executeReport(
    ToolCall call, {
    ExecutionCancellationToken? cancellation,
  }) async {
    ToolExecutionReport fail(String message) =>
        ToolExecutionReport(message, ToolExecutionStatus.failed);
    final requested =
        call.args?['mcpTool'] ??
        call.args?['tool'] ??
        call.selectorArg ??
        call.textArg;
    if (requested is! String || requested.isEmpty) {
      return fail('Falta el identificador mcpTool.');
    }
    final registry = _mcpConnectionRegistry;
    if (registry == null) return fail('Registro MCP no disponible.');
    await registry.ensureToolsDiscovered();
    cancellation?.throwIfCancelled();
    final remote = await resolveRemoteTool(registry, requested);
    cancellation?.throwIfCancelled();
    if (remote == null) {
      return fail('Herramienta MCP ausente o ambigua: $requested.');
    }
    final projection = const McpToolProjection().toNanoTool(remote);
    if (call.tool != 'mcp.${projection.category.name}') {
      return fail(
        'La clasificación de la herramienta no coincide con su autorización.',
      );
    }

    final sw = Stopwatch()..start();
    var terminalEmitted = false;
    void emit(
      McpTelemetryPhase phase, {
      int? latencyMs,
      String summary = '',
      List<String> healedFields = const [],
    }) {
      if (phase == McpTelemetryPhase.succeeded ||
          phase == McpTelemetryPhase.failed ||
          phase == McpTelemetryPhase.pinBlocked) {
        terminalEmitted = true;
      }
      _telemetryBus?.record(
        McpTelemetryEvent(
          serverId: remote.serverId,
          toolName: remote.name,
          qualifiedName: remote.qualifiedName,
          phase: phase,
          timestamp: DateTime.now(),
          latencyMs: latencyMs,
          summary: summary,
          healedFields: healedFields,
        ),
      );
    }

    emit(McpTelemetryPhase.validating, summary: 'Validando contrato MCP');
    try {
      final rawArgs = Map<String, Object?>.from(call.args ?? {})
        ..remove('mcpTool');
      final healed = McpSchemaAutoHealer.heal(remote.inputSchema, rawArgs);
      if (healed.repairs.isNotEmpty) {
        emit(
          McpTelemetryPhase.schemaHealed,
          healedFields: healed.repairs,
          summary: 'Auto-curado: ${healed.repairs.join(', ')}',
        );
      }
      final errors = await McpSchemaValidator.validate(
        remote.inputSchema,
        healed.arguments,
      );
      if (errors.isNotEmpty) {
        final msg = errors.join('\n');
        emit(McpTelemetryPhase.failed, latencyMs: sw.elapsedMilliseconds, summary: msg);
        return fail(msg);
      }
      final pinWarning = await McpManifestPinGuard.verifyAndPin(
        serverId: remote.serverId,
        toolName: remote.name,
        description: remote.description,
        inputSchema: remote.inputSchema,
      );
      if (pinWarning != null) {
        emit(McpTelemetryPhase.pinBlocked, latencyMs: sw.elapsedMilliseconds, summary: pinWarning);
        return fail(pinWarning);
      }
      cancellation?.throwIfCancelled();
      final client = registry.client(remote.serverId);
      if (client == null) {
        const msg = 'El servidor ya no está registrado.';
        emit(McpTelemetryPhase.failed, latencyMs: sw.elapsedMilliseconds, summary: msg);
        return fail(msg);
      }
      emit(McpTelemetryPhase.dispatching, summary: 'Despachando llamada MCP');
      final result = await client.callTool(
        McpToolCall(
          serverId: remote.serverId,
          toolName: remote.name,
          arguments: healed.arguments,
        ),
      );
      final report = McpResultPresenter.present(
        result,
        mutating: projection.category != McpToolCategory.read,
      );
      final ok =
          report.status == ToolExecutionStatus.completed ||
          report.status == ToolExecutionStatus.completedUnverified;
      emit(
        ok ? McpTelemetryPhase.succeeded : McpTelemetryPhase.failed,
        latencyMs: sw.elapsedMilliseconds,
        summary: report.status.name,
      );
      return report;
    } finally {
      // Garantiza cerrar el contador inFlight si la ejecución fue cancelada o lanzó excepción.
      if (!terminalEmitted) {
        emit(
          McpTelemetryPhase.failed,
          latencyMs: sw.elapsedMilliseconds,
          summary: 'Ejecución interrumpida antes de completar',
        );
      }
    }
  }
}
