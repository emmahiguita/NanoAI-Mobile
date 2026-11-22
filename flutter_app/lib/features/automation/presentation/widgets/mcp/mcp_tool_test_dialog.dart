import 'dart:convert';
import 'package:flutter/material.dart';

import '../../../engine/execution/agent_tool_dispatcher.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_execution_telemetry.dart';
import '../../../engine/mcp/mcp_tool_projection.dart';
import '../../automation_visual_theme.dart';
import 'mcp_graph_components.dart';

part 'mcp_tool_workbench_body.part.dart';
part 'mcp_tool_workbench_form.part.dart';
part 'mcp_tool_workbench_helpers.part.dart';

/// Inspecciona la herramienta o abre el banco de pruebas gobernado por [PolicyEngine].
Future<void> showMcpToolTestDialog({
  required BuildContext context,
  required McpGraphNode node,
  required McpConnectionRegistry registry,
  required AutomationVisualPalette visual,
  AgentToolDispatcher? dispatcher,
  McpExecutionTelemetryBus? telemetryBus,
}) async {
  final serverId = node.metadata['server_id'] as String?;
  final tools = registry.lastTools.values.where(
    (tool) => tool.serverId == serverId && tool.name == node.title,
  );
  final tool = tools.isEmpty ? null : tools.first;
  final client = serverId == null ? null : registry.client(serverId);

  if (dispatcher != null && tool != null) {
    return showDialog<void>(
      context: context,
      builder: (_) => _McpToolWorkbenchDialog(
        tool: tool,
        clientState: client?.state,
        visual: visual,
        dispatcher: dispatcher,
        telemetryBus: telemetryBus,
      ),
    );
  }

  final fields = tool == null
      ? const <_SchemaFieldSpec>[]
      : _parseSchemaFields(tool.inputSchema);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: visual.surface,
      title: Text(
        'Información de herramienta',
        style: TextStyle(color: visual.text),
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: _ReadOnlyToolInfoBody(
            serverId: tool?.serverId ?? serverId ?? 'sin identificar',
            toolName: tool?.name ?? node.title,
            stateLabel: client?.state.name ?? 'no registrado',
            description: tool?.description ?? '',
            fields: fields,
            visual: visual,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: TextButton.styleFrom(foregroundColor: visual.textMuted),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

/// Cuerpo estructurado de solo lectura cuando la ejecución directa no está activa.
class _ReadOnlyToolInfoBody extends StatelessWidget {
  const _ReadOnlyToolInfoBody({
    required this.serverId,
    required this.toolName,
    required this.stateLabel,
    required this.description,
    required this.fields,
    required this.visual,
  });

  final String serverId;
  final String toolName;
  final String stateLabel;
  final String description;
  final List<_SchemaFieldSpec> fields;
  final AutomationVisualPalette visual;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Servidor: $serverId\nHerramienta: $toolName\nEstado: $stateLabel',
        style: TextStyle(color: visual.text, fontSize: 12.5, height: 1.45),
      ),
      if (description.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          description,
          style: TextStyle(color: visual.textMuted, fontSize: 12, height: 1.4),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        fields.isEmpty
            ? 'No requiere parámetros de entrada.'
            : 'Parámetros (${fields.length}): ${fields.map((f) => f.name).join(', ')}',
        style: TextStyle(
          color: visual.text,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Las anotaciones del servidor no conceden autorización. '
        'Solicita la ejecución desde el agente para aplicar sus controles.',
        style: TextStyle(color: visual.textMuted, fontSize: 11.5, height: 1.35),
      ),
    ],
  );
}
