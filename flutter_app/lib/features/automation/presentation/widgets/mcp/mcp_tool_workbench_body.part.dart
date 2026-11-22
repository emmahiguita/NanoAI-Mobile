part of 'mcp_tool_test_dialog.dart';

/// Banco de pruebas gobernado: formulario tipado por esquema y ejecución vía [runToolGuarded].
class _McpToolWorkbenchDialog extends StatefulWidget {
  const _McpToolWorkbenchDialog({
    required this.tool,
    required this.clientState,
    required this.visual,
    required this.dispatcher,
    this.telemetryBus,
  });

  final McpRemoteTool tool;
  final McpConnectionState? clientState;
  final AutomationVisualPalette visual;
  final AgentToolDispatcher dispatcher;
  final McpExecutionTelemetryBus? telemetryBus;

  @override
  State<_McpToolWorkbenchDialog> createState() =>
      _McpToolWorkbenchDialogState();
}

class _McpToolWorkbenchDialogState extends State<_McpToolWorkbenchDialog> {
  late final List<_SchemaFieldSpec> _fields;
  late final TextEditingController _argsController;
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, bool> _boolValues = {};
  bool _advancedJson = false;
  bool _running = false;
  String? _jsonError;
  ToolOutcome? _outcome;
  int? _elapsedMs;

  @override
  void initState() {
    super.initState();
    _fields = _parseSchemaFields(widget.tool.inputSchema);
    for (final f in _fields) {
      if (f.type == 'boolean') {
        _boolValues[f.name] = false;
      } else {
        _textCtrls[f.name] = TextEditingController();
      }
    }
    _argsController = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(_buildSchemaTemplate(_fields)),
    );
  }

  @override
  void dispose() {
    _argsController.dispose();
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _updateView(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<void> _execute({ToolCall? explicitConfirmedCall}) async {
    if (_running) return;
    final ToolCall call;
    if (explicitConfirmedCall != null) {
      call = explicitConfirmedCall;
    } else {
      final resolved = _resolveWorkbenchArgs(
        advancedJson: _advancedJson,
        rawJson: _argsController.text,
        fields: _fields,
        textCtrls: _textCtrls,
        boolValues: _boolValues,
      );
      if (resolved.error != null) {
        setState(() => _jsonError = resolved.error);
        return;
      }
      final category = const McpToolProjection().toNanoTool(widget.tool).category;
      call = ToolCall(
        tool: 'mcp.${category.name}',
        args: {...?resolved.args, 'mcpTool': widget.tool.qualifiedName},
      );
    }

    setState(() {
      _running = true;
      _jsonError = null;
    });
    final sw = Stopwatch()..start();
    try {
      final res = await widget.dispatcher.runToolGuarded(
        call,
        humanInitiated: true,
        confirmed: explicitConfirmedCall != null,
      );
      sw.stop();
      if (!mounted) return;
      setState(() {
        _running = false;
        _outcome = res;
        _elapsedMs = sw.elapsedMilliseconds;
      });
    } on Object catch (e) {
      sw.stop();
      if (!mounted) return;
      setState(() {
        _running = false;
        _jsonError = 'Error en ejecución: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visual = widget.visual;
    final category = const McpToolProjection().toNanoTool(widget.tool).category;
    return AlertDialog(
      backgroundColor: visual.surface,
      title: Text(
        widget.tool.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: visual.text, fontSize: 16),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.tool.serverId} · mcp.${category.name} · '
                '${widget.clientState?.name ?? "no registrado"}',
                style: TextStyle(
                  color: visual.accent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.tool.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  widget.tool.description,
                  style: TextStyle(color: visual.textMuted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              _buildArgumentsSection(visual),
              if (_outcome != null) ...[
                const SizedBox(height: 12),
                _McpToolOutcomeCard(
                  outcome: _outcome!,
                  elapsedMs: _elapsedMs,
                  running: _running,
                  visual: visual,
                  onConfirm: () => _execute(
                    explicitConfirmedCall: _outcome!.pendingCall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _running ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: visual.textMuted),
          child: const Text('Cerrar'),
        ),
        FilledButton(
          onPressed: _running ? null : () => _execute(),
          style: FilledButton.styleFrom(
            backgroundColor: visual.accent,
            foregroundColor: visual.onAccent,
          ),
          child: Text(_running ? 'Ejecutando…' : 'Ejecutar con Gobernanza'),
        ),
      ],
    );
  }
}
