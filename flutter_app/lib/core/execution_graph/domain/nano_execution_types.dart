import 'package:flutter/material.dart';

/// Define los roles de participantes y subsistemas que intervienen
/// en la orquestación del agente Nano.
///
/// Cada tipo mapea a una capability real del sistema (terminal PTY,
/// browser, MCP tools, motor local de modelos o interfaz Android).
enum NanoNodeType {
  user,
  agent,
  terminal,
  browser,
  mcp,
  automation,
  model,
  android,
}

/// Estados de ciclo de vida de un nodo o paso de ejecución.
///
/// Mapea fielmente con la gobernanza de Nano: [waitingApproval]
/// se activa cuando un paso irreversible requiere confirmación humana.
enum NanoNodeStatus {
  pending,
  running,
  completed,
  failed,
  waitingApproval,
}

/// Extensiones para obtener metadatos visuales semánticos y accesibles
/// según el tipo y estado de los nodos.
extension NanoNodeTypePresentation on NanoNodeType {
  String get displayName {
    switch (this) {
      case NanoNodeType.user:
        return 'Usuario';
      case NanoNodeType.agent:
        return 'Nano Agent';
      case NanoNodeType.terminal:
        return 'Terminal Shell';
      case NanoNodeType.browser:
        return 'Navegador Web';
      case NanoNodeType.mcp:
        return 'Protocolo MCP';
      case NanoNodeType.automation:
        return 'Automatización';
      case NanoNodeType.model:
        return 'Modelo LLM';
      case NanoNodeType.android:
        return 'Android OS';
    }
  }

  IconData get iconData {
    switch (this) {
      case NanoNodeType.user:
        return Icons.person_outline_rounded;
      case NanoNodeType.agent:
        return Icons.smart_toy_outlined;
      case NanoNodeType.terminal:
        return Icons.terminal_rounded;
      case NanoNodeType.browser:
        return Icons.language_rounded;
      case NanoNodeType.mcp:
        return Icons.hub_outlined;
      case NanoNodeType.automation:
        return Icons.alt_route_rounded;
      case NanoNodeType.model:
        return Icons.memory_rounded;
      case NanoNodeType.android:
        return Icons.phone_android_rounded;
    }
  }

  Color get accentColor {
    switch (this) {
      case NanoNodeType.user:
        return const Color(0xFF64B5F6); // Azul cielo
      case NanoNodeType.agent:
        return const Color(0xFF81C784); // Verde esmeralda
      case NanoNodeType.terminal:
        return const Color(0xFFFFB74D); // Naranja terminal
      case NanoNodeType.browser:
        return const Color(0xFF4DD0E1); // Cian web
      case NanoNodeType.mcp:
        return const Color(0xFFBA68C8); // Púrpura integración
      case NanoNodeType.automation:
        return const Color(0xFFFF8A65); // Coral flujo
      case NanoNodeType.model:
        return const Color(0xFF9575CD); // Índigo inferencia
      case NanoNodeType.android:
        return const Color(0xFFAED581); // Verde Android
    }
  }
}

extension NanoNodeStatusPresentation on NanoNodeStatus {
  Color get statusColor {
    switch (this) {
      case NanoNodeStatus.pending:
        return const Color(0xFF9E9E9E);
      case NanoNodeStatus.running:
        return const Color(0xFF29B6F6);
      case NanoNodeStatus.completed:
        return const Color(0xFF66BB6A);
      case NanoNodeStatus.failed:
        return const Color(0xFFEF5350);
      case NanoNodeStatus.waitingApproval:
        return const Color(0xFFFFA726);
    }
  }

  String get label {
    switch (this) {
      case NanoNodeStatus.pending:
        return 'En espera';
      case NanoNodeStatus.running:
        return 'En curso';
      case NanoNodeStatus.completed:
        return 'Completado';
      case NanoNodeStatus.failed:
        return 'Falló';
      case NanoNodeStatus.waitingApproval:
        return 'Requiere Aprobación';
    }
  }
}
