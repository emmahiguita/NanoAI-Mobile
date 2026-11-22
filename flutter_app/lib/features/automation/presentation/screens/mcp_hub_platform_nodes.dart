part of 'mcp_skills_hub_screen.dart';

/// Presentación MCP: nodos base de plataforma usando exclusivamente la paleta Nano.
extension _McpHubPlatformNodes on _McpSkillsHubScreenState {
  List<McpGraphNode> _platformNodes(
    AutomationVisualPalette visual,
    Offset centerOffset,
    String deviceModel,
    int? appsCount,
  ) {
    final colors = visual.resolvedColors;
    final heroAccent =
        colors.accent == colors.secondary ? colors.nanoTurquoise : colors.accent;
    final mcpRegistry = ref.watch(mcpConnectionRegistryProvider);
    final connectedServerIds = mcpRegistry.connectedServerIds;
    final mcpTools = mcpRegistry.lastTools;
    final accessibility = ref.watch(mcpAccessibilityStatusProvider).valueOrNull;
    return <McpGraphNode>[
      // 1. Nodo Central: Core
      McpGraphNode(
        id: 'core',
        title: 'Nano Core Engine',
        subtitle: 'Orquestador Local ($deviceModel)',
        type: McpGraphNodeType.core,
        offset: centerOffset,
        icon: Icons.psychology_rounded,
        statusColor: heroAccent,
        metadata: {
          'status': mcpRegistry.lastSnapshot == null
              ? 'SIN CONSULTAR'
              : mcpRegistry.lastSnapshot!.failures.isEmpty
              ? 'CATÁLOGO CONSULTADO'
              : 'CATÁLOGO PARCIAL',
          'mode': 'Candidate-First Local',
          'device': deviceModel,
          'installed_apps': appsCount,
          'servers_connected': connectedServerIds.length,
          'tools_loaded': mcpTools.length,
        },
      ),
      // 2. Capacidades de Plataforma del Dispositivo
      McpGraphNode(
        id: 'plat.accessibility',
        title: 'Accesibilidad',
        subtitle: accessibility == null
            ? 'Sin verificar'
            : accessibility
            ? 'Conectado'
            : 'Desconectado',
        type: McpGraphNodeType.platform,
        offset: centerOffset + const Offset(-240, -120),
        icon: Icons.accessibility_new_rounded,
        statusColor: accessibility == true
            ? colors.success
            : accessibility == false
            ? colors.warning
            : visual.textMuted,
        metadata: {
          'service': 'Accesibilidad de Android',
          'status': accessibility == null
              ? 'DESCONOCIDO'
              : accessibility
              ? 'CONECTADO'
              : 'DESCONECTADO',
          'features': 'Lectura de pantalla, toques y gestos',
        },
      ),
      McpGraphNode(
        id: 'plat.linux',
        title: 'Linux Runtime',
        subtitle: 'PTY & Shell NDK',
        type: McpGraphNodeType.platform,
        offset: centerOffset + const Offset(-270, 0),
        icon: Icons.terminal_rounded,
        statusColor: colors.accentLavender,
        metadata: const {
          'backend': 'pty_session_registry (C/JNI)',
          'safety': 'Limpieza no bloqueante WNOHANG',
        },
      ),
      McpGraphNode(
        id: 'plat.nls',
        title: 'Notificaciones',
        subtitle: 'NLS + RemoteInput',
        type: McpGraphNodeType.platform,
        offset: centerOffset + const Offset(-240, 120),
        icon: Icons.mark_chat_read_rounded,
        statusColor: colors.nanoCyan,
        metadata: const {
          'service': 'AgentNotificationListenerService',
          'replies': 'Respuesta rápida directa en línea',
        },
      ),
      // 3. Skills Nativas del Dispositivo
      McpGraphNode(
        id: 'skill.open_app',
        title: 'Open App',
        subtitle: 'Skill Catálogo',
        type: McpGraphNodeType.skill,
        offset: centerOffset + const Offset(190, 120),
        icon: Icons.launch_rounded,
        statusColor: colors.nanoViolet,
        metadata: const {
          'id': 'open_app',
          'grounded': 'Catálogo de apps instaladas',
          'type': 'CandidateProvider',
        },
      ),
      McpGraphNode(
        id: 'skill.system_nav',
        title: 'System Nav',
        subtitle: 'Skill Intents',
        type: McpGraphNodeType.skill,
        offset: centerOffset + const Offset(290, 190),
        icon: Icons.settings_suggest_rounded,
        statusColor: colors.nanoViolet,
        metadata: const {
          'id': 'system_navigation',
          'grounded': 'Catálogo de intents del sistema',
          'type': 'CandidateProvider',
        },
      ),
      McpGraphNode(
        id: 'skill.notifications',
        title: 'Read Alerts',
        subtitle: 'Skill NLS',
        type: McpGraphNodeType.skill,
        offset: centerOffset + const Offset(160, 230),
        icon: Icons.notifications_active_outlined,
        statusColor: colors.nanoViolet,
        metadata: const {
          'id': 'read_notifications',
          'grounded': 'Servicio de notificaciones',
          'type': 'CandidateProvider',
        },
      ),
    ];
  }
}
