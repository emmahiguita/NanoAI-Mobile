// nano_flow_graph.dart — Modelos del grafo de pantallas y transiciones descubiertas.
//
// QUÉ HACE:
// Define [NanoFlowControl], [NanoFlowScreenNode], [NanoFlowTransitionEdge] y
// [NanoFlowScanResult] para representar un flujo multi-pantalla escaneado.
//
// CÓMO FUNCIONA:
// Separa la estructura pura de datos del cálculo de huellas y filtrado de seguridad
// (ubicados en `nano_flow_signature.dart`).
//
// POR QUÉ EXISTE:
// Mantiene los contratos del grafo ligeros y debajo de 200 líneas (SRP).
library;

import 'nano_qa_step_runner.dart';

/// Control interactivo candidato dentro de una pantalla descubierta.
final class NanoFlowControl {
  const NanoFlowControl({
    required this.key,
    required this.id,
    required this.label,
    required this.editable,
    required this.preferId,
  });

  final String key;
  final String id;
  final String label;
  final bool editable;
  final bool preferId;
}

/// Nodo de pantalla único descubierto durante el recorrido de flujo.
final class NanoFlowScreenNode {
  const NanoFlowScreenNode({
    required this.index,
    required this.signature,
    required this.packageName,
    required this.anchorText,
    required this.controls,
  });

  final int index;
  final String signature;
  final String packageName;
  final String anchorText;
  final List<NanoFlowControl> controls;
}

/// Transición verificada entre dos pantallas mediante una acción real.
final class NanoFlowTransitionEdge {
  const NanoFlowTransitionEdge({
    required this.fromIndex,
    required this.toIndex,
    required this.action,
    required this.target,
    required this.elapsedMs,
  });

  final int fromIndex;
  final int toIndex;
  final NanoQaAction action;
  final String target;
  final int elapsedMs;
}

/// Resultado completo del escaneo de flujo multi-pantalla.
final class NanoFlowScanResult {
  const NanoFlowScanResult({
    required this.targetPackage,
    required this.completed,
    required this.summary,
    required this.screens,
    required this.edges,
    required this.steps,
    required this.elapsedMs,
  });

  final String targetPackage;
  final bool completed;
  final String summary;
  final List<NanoFlowScreenNode> screens;
  final List<NanoFlowTransitionEdge> edges;
  final List<NanoQaStep> steps;
  final int elapsedMs;
}
