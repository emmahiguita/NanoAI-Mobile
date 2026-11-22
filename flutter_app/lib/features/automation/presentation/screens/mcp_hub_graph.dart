part of 'mcp_skills_hub_screen.dart';

/// Explora ramas reales del catálogo en escena 3D vectorial; inspeccionar nunca ejecuta tools.
extension _McpHubGraph on _McpSkillsHubScreenState {
  /// Selecciona una rama y proyecta la constelación interactiva 3D en el visor.
  Widget _buildLiveGraphTab(AutomationVisualPalette visual) {
    final registry = ref.watch(mcpConnectionRegistryProvider);
    final telemetry = ref.watch(mcpTelemetryBusProvider);
    final dispatcher = ref.read(agentDispatcherProvider);
    final resolved = _resolveBranchConstellation(visual);
    final selected = resolved.selected;
    final servers = resolved.servers;
    final branch = resolved.branch;
    final layout = resolved.layout;
    final rootId = layout.nodes.first.id;
    final coreMetrics = telemetry.metricsForNode('core');
    final engineLabel = _nativeCpp3D ? 'C++20 3D' : 'Motor 3D';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: GlassSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  radius: 20,
                  borderWidth: 0,
                  depth: 0.25,
                  interactive: false,
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selected?.id ?? 'overview',
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: visual.surface,
                      iconEnabledColor: visual.textMuted,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: visual.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'overview',
                          child: Text('Nano · vista general'),
                        ),
                        for (final server in servers)
                          DropdownMenuItem(
                            value: server.id,
                            child: Text(server.title, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (value) => _update(() => _graphServer = value),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GlassSurface(
                padding: EdgeInsets.zero,
                radius: 20,
                borderWidth: 0,
                depth: 0.25,
                interactive: false,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _update(() => _showGraph = false),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.view_list_rounded, size: 17, color: visual.text),
                        const SizedBox(width: 5),
                        Text(
                          'Lista',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: visual.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 2),
          child: Text(
            coreMetrics != null && coreMetrics.totalCalls > 0
                ? '${branch.length} nodos · $engineLabel · '
                      '${coreMetrics.totalCalls} calls · '
                      '${coreMetrics.emaLatencyMs.round()}ms'
                : '${branch.length} nodos · $engineLabel · '
                      'pellizca para zoom · doble toque enfoca',
            style: TextStyle(fontSize: 11, color: visual.textMuted),
          ),
        ),
        Expanded(
          child: McpGraphViewport(
            key: ValueKey('$rootId:${layout.nodes.map((n) => n.id).join(',')}'),
            visual: visual,
            extraControls: [
              IconButton(
                tooltip: 'Alternar perspectiva 3D',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                icon: const Icon(Icons.threed_rotation_rounded, size: 19),
                color: _orbit3D ? visual.accent : visual.text,
                onPressed: () => _update(() => _orbit3D = !_orbit3D),
              ),
              IconButton(
                tooltip: _freePhysics
                    ? 'Física elástica anclada'
                    : 'Física orgánica libre',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                icon: Icon(
                  _freePhysics ? Icons.anchor_rounded : Icons.hub_rounded,
                  size: 19,
                ),
                color: _freePhysics ? visual.accent : visual.text,
                onPressed: () => _update(() => _freePhysics = !_freePhysics),
              ),
              IconButton(
                tooltip: 'Reiniciar distribución',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                icon: const Icon(Icons.restart_alt_rounded, size: 19),
                color: visual.text,
                onPressed: () => _update(() {
                  _freePhysics = false;
                  _graphResetToken++;
                }),
              ),
            ],
            builder: (context, viewportSize, cameraBridge) => McpGraphCanvas(
              worldSize: layout.worldSize,
              viewportSize: viewportSize,
              cameraBridge: cameraBridge,
              nodes: layout.nodes,
              edges: layout.links,
              visual: visual,
              telemetryBus: telemetry,
              freePhysics: _freePhysics,
              orbit3D: _orbit3D,
              resetToken: _graphResetToken,
              onNativeEngineDetected: (v) {
                if (_nativeCpp3D != v) _update(() => _nativeCpp3D = v);
              },
              onNodeTap: (node) => showMcpNodeDetailsSheet(
                context: context,
                node: node,
                visual: visual,
                metrics: telemetry.metricsForNode(node.id),
                onExploreServer: (serverNodeId) =>
                    _update(() => _graphServer = serverNodeId),
                onTestTool: (target) => showMcpToolTestDialog(
                  context: context,
                  node: target,
                  registry: registry,
                  visual: visual,
                  dispatcher: dispatcher,
                  telemetryBus: telemetry,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
