part of 'mcp_graph_components.dart';

/// Ventana flotante estructurada de inspección de nodo sobre [GlassSurface], sin JSON crudo.
void showMcpNodeDetailsSheet({
  required BuildContext context,
  required McpGraphNode node,
  required AutomationVisualPalette visual,
  required void Function(McpGraphNode node) onTestTool,
  void Function(String serverNodeId)? onExploreServer,
  McpNodeMetrics? metrics,
}) {
  final status = _resolveHonestStatus(node, visual);
  showNanoGlassWindow<void>(
    context: context,
    builder: (context) {
      final isDark = visual.isDark;
      final desc = node.metadata['description']?.toString().trim() ?? '';
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailsHeader(node, visual),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: status.color.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: status.color.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  Icon(status.icon, size: 16, color: status.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.label,
                      style: TextStyle(
                        color: status.color,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (metrics != null &&
                (metrics.totalCalls > 0 || metrics.inFlight > 0)) ...[
              const SizedBox(height: 10),
              _detailsMetricsStrip(metrics, visual),
            ],
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 12),
              _detailsDescriptionCard(desc, visual),
            ],
            const SizedBox(height: 14),
            _detailsPropertiesCard(node.metadata, visual),
            if (node.type == McpGraphNodeType.tool) ...[
              const SizedBox(height: 14),
              _detailsSchemaParamsSection(node.metadata['schema'], visual),
            ],
            if (node.type == McpGraphNodeType.tool ||
                (node.type == McpGraphNodeType.mcp &&
                    onExploreServer != null)) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: visual.accent,
                    foregroundColor: visual.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    node.type == McpGraphNodeType.tool
                        ? Icons.play_circle_fill_rounded
                        : Icons.hub_rounded,
                    size: 20,
                  ),
                  label: Text(
                    node.type == McpGraphNodeType.tool
                        ? 'Probar herramienta con gobernanza'
                        : 'Explorar herramientas en el mapa',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (node.type == McpGraphNodeType.tool) {
                      onTestTool(node);
                    } else {
                      onExploreServer?.call(node.id);
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
