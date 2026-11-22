import '../domain/nano_tool_risk_level.dart';

/// Decisión emitida por el Safety Gateway de Nano antes de despachar a NanoRuntime.
enum GatewayDecisionType {
  /// Ejecución automática segura (R0 o R1 con alta confianza).
  allowImmediate,

  /// Requiere confirmación del usuario en UI (R2: mensajes a terceros, etc.).
  requireUserConfirmation,

  /// Requiere confirmación estricta con advertencia de irreversibilidad (R3).
  requireStrictConfirmation,

  /// La confianza del modelo es insuficiente; solicita aclaración o reformulación.
  requestClarification,
}

class GatewayDecision {
  const GatewayDecision({
    required this.type,
    required this.toolName,
    required this.risk,
    required this.confidence,
    required this.reason,
  });

  final GatewayDecisionType type;
  final String toolName;
  final NanoToolRiskLevel risk;
  final double confidence;
  final String reason;

  bool get isAllowedWithoutConfirmation =>
      type == GatewayDecisionType.allowImmediate;
}

/// Safety Gateway de Nano: Evalúa la tupla (confidence, riskLevel) (Fase 4).
class NanoSafetyGateway {
  const NanoSafetyGateway({
    this.minConfidenceThreshold = 0.65,
    this.highConfidenceThreshold = 0.85,
  });

  final double minConfidenceThreshold;
  final double highConfidenceThreshold;

  /// Evalúa si la llamada extraída por Needle puede ser despachada a NanoRuntime.
  GatewayDecision evaluate({
    required String toolName,
    required double confidence,
  }) {
    final risk = NanoToolRiskResolver.resolveForTool(toolName);

    // Si la confianza del modelo es muy baja, pide aclaración independientemente del riesgo.
    if (confidence < minConfidenceThreshold) {
      return GatewayDecision(
        type: GatewayDecisionType.requestClarification,
        toolName: toolName,
        risk: risk,
        confidence: confidence,
        reason: 'Confianza de interpretación insuficiente (${(confidence * 100).toStringAsFixed(0)}%). Por favor confirma o aclara tu solicitud.',
      );
    }

    switch (risk) {
      case NanoToolRiskLevel.r0Read:
        return GatewayDecision(
          type: GatewayDecisionType.allowImmediate,
          toolName: toolName,
          risk: risk,
          confidence: confidence,
          reason: 'Acción de lectura segura e idempotente.',
        );

      case NanoToolRiskLevel.r1DeviceReversible:
        return GatewayDecision(
          type: GatewayDecisionType.allowImmediate,
          toolName: toolName,
          risk: risk,
          confidence: confidence,
          reason: 'Acción reversible en el dispositivo.',
        );

      case NanoToolRiskLevel.r2ExternalAction:
        return GatewayDecision(
          type: GatewayDecisionType.requireUserConfirmation,
          toolName: toolName,
          risk: risk,
          confidence: confidence,
          reason: 'Acción externa visible (envío de mensaje a terceros). Requiere aprobación previa.',
        );

      case NanoToolRiskLevel.r3Destructive:
        return GatewayDecision(
          type: GatewayDecisionType.requireStrictConfirmation,
          toolName: toolName,
          risk: risk,
          confidence: confidence,
          reason: 'Acción destructiva o sensible. Confirmación obligatoria con seguro de bloqueo.',
        );
    }
  }
}
