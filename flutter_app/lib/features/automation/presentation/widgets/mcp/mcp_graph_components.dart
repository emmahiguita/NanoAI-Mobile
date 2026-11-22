import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../../engine/mcp/mcp_execution_telemetry.dart';
import '../../automation_visual_theme.dart';
import 'mcp_graph_3d_projection.dart';
import 'mcp_graph_physics.dart';
import 'mcp_graph_viewport.dart';
import 'mcp_neural_shader_backdrop.dart';

part 'mcp_graph_node_details.dart';
part 'mcp_graph_node_details_sections.part.dart';
part 'mcp_graph_node_details_schema.part.dart';
part 'mcp_graph_edge_painter.part.dart';
part 'mcp_graph_ribbon_fx.part.dart';
part 'mcp_graph_painter_fx.part.dart';
part 'mcp_graph_orb_labels.part.dart';
part 'mcp_graph_scene_layer.part.dart';
part 'mcp_graph_scene_camera.part.dart';
part 'mcp_graph_scene_gestures.part.dart';
part 'mcp_graph_canvas.part.dart';

/// Tipos de nodos representables en la topología de Nano AI.
enum McpGraphNodeType { core, mcp, tool, skill, platform }

/// Nodo inmutable de la constelación 3D de capacidades MCP y Skills.
class McpGraphNode {
  const McpGraphNode({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.offset,
    required this.icon,
    required this.statusColor,
    required this.metadata,
  });

  final String id;
  final String title;
  final String subtitle;
  final McpGraphNodeType type;
  final Offset offset;
  final IconData icon;
  final Color statusColor;
  final Map<String, dynamic> metadata;

  McpGraphNode copyWith({
    String? id,
    String? title,
    String? subtitle,
    McpGraphNodeType? type,
    Offset? offset,
    IconData? icon,
    Color? statusColor,
    Map<String, dynamic>? metadata,
  }) {
    return McpGraphNode(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      type: type ?? this.type,
      offset: offset ?? this.offset,
      icon: icon ?? this.icon,
      statusColor: statusColor ?? this.statusColor,
      metadata: metadata ?? this.metadata,
    );
  }
}

/// Conexión sináptica orientada entre dos nodos de la constelación.
class McpGraphEdge {
  const McpGraphEdge({
    required this.from,
    required this.to,
    required this.color,
  });

  final String from;
  final String to;
  final Color color;
}

/// Resuelve color semántico de onda expansiva usando los tokens del tema Nano.
Color _shockColorForPhase(
  McpTelemetryPhase phase,
  AutomationVisualPalette visual,
) => switch (phase) {
  McpTelemetryPhase.succeeded => visual.success,
  McpTelemetryPhase.schemaHealed => visual.resolvedColors.info,
  McpTelemetryPhase.dispatching => visual.resolvedColors.warning,
  McpTelemetryPhase.failed ||
  McpTelemetryPhase.pinBlocked => visual.resolvedColors.error,
  McpTelemetryPhase.validating => visual.accent,
};
