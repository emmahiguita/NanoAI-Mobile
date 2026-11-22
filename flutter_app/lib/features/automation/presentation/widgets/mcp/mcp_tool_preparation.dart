import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_schema_validator.dart';
import '../../automation_visual_theme.dart';

part 'mcp_tool_preparation_content.part.dart';

/// Prepara argumentos comprobados y copia un comando para el agente con interfaz limpia.
Future<void> showMcpToolPreparation(BuildContext context, McpRemoteTool tool) =>
    showDialog<void>(
      context: context,
      builder: (_) => _McpToolPreparation(tool: tool),
    );

class _McpToolPreparation extends StatefulWidget {
  const _McpToolPreparation({required this.tool});
  final McpRemoteTool tool;
  @override
  State<_McpToolPreparation> createState() => _McpToolPreparationState();
}

class _McpToolPreparationState extends State<_McpToolPreparation> {
  final _arguments = TextEditingController(text: '{}');
  String? _feedback;
  bool _busy = false;

  @override
  void dispose() {
    _arguments.dispose();
    super.dispose();
  }

  void _formatJson() {
    try {
      final decoded = jsonDecode(_arguments.text);
      final formatted = const JsonEncoder.withIndent('  ').convert(decoded);
      setState(() {
        _arguments.text = formatted;
        _feedback = null;
      });
    } on FormatException {
      setState(() => _feedback = 'JSON no válido para formatear.');
    }
  }

  Future<void> _copy() async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final decoded = jsonDecode(_arguments.text);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      final problems = await McpSchemaValidator.validate(
        widget.tool.inputSchema,
        decoded,
      );
      if (!mounted) return;
      if (problems.isNotEmpty) {
        setState(() => _feedback = problems.join('\n'));
        return;
      }
      await Clipboard.setData(
        ClipboardData(
          text: '@mcp call ${widget.tool.qualifiedName} ${jsonEncode(decoded)}',
        ),
      );
      if (mounted) {
        setState(() => _feedback = 'Comando copiado al portapapeles.');
      }
    } on FormatException {
      if (mounted) setState(() => _feedback = 'Escribe un objeto JSON completo y válido.');
    } on Object {
      if (mounted) setState(() => _feedback = 'No se pudo preparar el comando.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final isDark = visual.isDark;
    final editorBg = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFFF7F8FA);
    final editorBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.10);

    return AlertDialog(
      backgroundColor: visual.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      title: Row(
        children: [
          Icon(Icons.terminal_rounded, size: 22, color: visual.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Preparar llamada',
              style: TextStyle(
                color: visual.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: _buildContent(context, visual, editorBg, editorBorder),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: visual.textMuted),
          child: const Text('Cerrar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _copy,
          child: Text(_busy ? 'Validando…' : 'Validar y copiar'),
        ),
      ],
    );
  }
}
