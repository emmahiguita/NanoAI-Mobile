part of 'mcp_graph_components.dart';

/// Cabecera, métricas, descripciones y etiquetas en español del inspector de nodo.
Widget _detailsHeader(McpGraphNode node, AutomationVisualPalette visual) => Row(
  children: [
    Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: node.statusColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(node.icon, color: node.statusColor, size: 24),
    ),
    const SizedBox(width: 14),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            node.title,
            style: TextStyle(
              color: visual.text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            node.subtitle,
            style: TextStyle(color: visual.textMuted, fontSize: 13),
          ),
        ],
      ),
    ),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: node.statusColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: node.statusColor.withValues(alpha: 0.4)),
      ),
      child: Text(
        _spanishNodeTypeLabel(node.type),
        style: TextStyle(
          color: node.statusColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  ],
);

String _spanishNodeTypeLabel(McpGraphNodeType type) => switch (type) {
  McpGraphNodeType.core => 'NÚCLEO',
  McpGraphNodeType.mcp => 'SERVIDOR',
  McpGraphNodeType.tool => 'HERRAMIENTA',
  McpGraphNodeType.skill => 'SKILL',
  McpGraphNodeType.platform => 'PLATAFORMA',
};

Widget _detailsDescriptionCard(String text, AutomationVisualPalette visual) =>
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: visual.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: visual.cardBorder),
      ),
      child: Text(
        text,
        style: TextStyle(color: visual.text, fontSize: 12.5, height: 1.4),
      ),
    );

Widget _detailsMetricsStrip(McpNodeMetrics m, AutomationVisualPalette visual) {
  final items = [
    if (m.inFlight > 0) ('En vuelo', '${m.inFlight}'),
    ('Llamadas', '${m.totalCalls}'),
    ('Éxitos', '${m.successCount}'),
    ('Curados', '${m.healedCount}'),
    if (m.emaLatencyMs > 0) ('EMA', '${m.emaLatencyMs.round()}ms'),
  ];
  return Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (final item in items)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: visual.inputFill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: visual.cardBorder),
          ),
          child: Text(
            '${item.$1}: ${item.$2}',
            style: TextStyle(
              color: visual.text,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    ],
  );
}

({String label, IconData icon, Color color}) _resolveHonestStatus(
  McpGraphNode node,
  AutomationVisualPalette visual,
) {
  final colors = visual.resolvedColors;
  final raw = node.metadata['status']?.toString().toUpperCase() ?? '';
  return switch (node.type) {
    McpGraphNodeType.mcp =>
      raw == 'CONNECTED'
          ? (
              label: 'Conectado · Pinning SHA-256 + Validación Schema',
              icon: Icons.verified_user_rounded,
              color: visual.success,
            )
          : (
              label: 'Desconectado · Sin sesión activa',
              icon: Icons.link_off_rounded,
              color: visual.textMuted,
            ),
    McpGraphNodeType.tool => (
      label: 'Herramienta descubierta · Validación Isolate + Auto-Healer',
      icon: Icons.shield_rounded,
      color: node.statusColor,
    ),
    McpGraphNodeType.platform => switch (raw) {
      'CONECTADO' => (
        label: 'Servicio activo en este dispositivo',
        icon: Icons.check_circle_outline_rounded,
        color: visual.success,
      ),
      'DESCONECTADO' => (
        label: 'Permiso pendiente en Ajustes del sistema',
        icon: Icons.warning_amber_rounded,
        color: colors.warning,
      ),
      'DESCONOCIDO' => (
        label: 'Estado pendiente de verificación',
        icon: Icons.help_outline_rounded,
        color: visual.textMuted,
      ),
      _ => (
        label: 'Componente local activo',
        icon: Icons.memory_rounded,
        color: node.statusColor,
      ),
    },
    McpGraphNodeType.core => (
      label: 'Orquestador Local · Gobernanza Política Activa',
      icon: Icons.security_rounded,
      color: visual.accent,
    ),
    McpGraphNodeType.skill => (
      label: 'Skill declarativa · Proveedor local verificado',
      icon: Icons.auto_fix_high_rounded,
      color: node.statusColor,
    ),
  };
}

String _spanishPropertyLabel(String key) => switch (key) {
  'status' => 'Estado',
  'mode' => 'Modo',
  'device' => 'Dispositivo',
  'installed_apps' => 'Apps instaladas',
  'servers_connected' => 'Servidores conectados',
  'tools_loaded' => 'Herramientas cargadas',
  'service' => 'Servicio',
  'features' => 'Capacidades',
  'backend' => 'Motor nativo',
  'safety' => 'Seguridad',
  'replies' => 'Respuestas',
  'id' => 'Identificador',
  'grounded' => 'Fuente verificada',
  'type' => 'Tipo',
  'server_id' => 'Servidor',
  'transport' => 'Transporte',
  'endpoint' => 'Enlace',
  'tools_count' => 'Herramientas',
  'qualified_name' => 'Nombre técnico',
  _ => key,
};
