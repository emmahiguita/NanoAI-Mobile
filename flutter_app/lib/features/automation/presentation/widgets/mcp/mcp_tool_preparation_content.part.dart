part of 'mcp_tool_preparation.dart';

/// Extension con el contenido del editor de argumentos y contrato JSON.
extension _McpToolPreparationContent on _McpToolPreparationState {
  /// Construye el cuerpo del diálogo con previsualización del esquema y editor.
  Widget _buildContent(
    BuildContext context,
    AutomationVisualPalette visual,
    Color editorBg,
    Color editorBorder,
  ) {
    final isDark = visual.isDark;
    return SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: visual.accent.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                widget.tool.qualifiedName,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: visual.accent,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.tool.description.isEmpty
                  ? 'Sin descripción.'
                  : widget.tool.description,
              style: TextStyle(
                color: visual.textMuted,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                collapsedIconColor: visual.textMuted,
                iconColor: visual.accent,
                title: Text(
                  'Ver contrato de argumentos',
                  style: TextStyle(
                    color: visual.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: editorBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: editorBorder, width: 0.6),
                    ),
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert(
                        widget.tool.inputSchema,
                      ),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: visual.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Argumentos JSON',
                  style: TextStyle(
                    color: visual.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _formatJson,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: Icon(
                    Icons.auto_fix_high_rounded,
                    size: 14,
                    color: visual.accent,
                  ),
                  label: Text(
                    'Formatear',
                    style: TextStyle(fontSize: 11, color: visual.accent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: editorBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: editorBorder, width: 0.8),
              ),
              child: TextField(
                controller: _arguments,
                minLines: 3,
                maxLines: 8,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: visual.text,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.all(12),
                  hintText: '{\n  "clave": "valor"\n}',
                  hintStyle: TextStyle(fontSize: 12, color: visual.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Copiar no ejecuta. Enviar el comando al agente autoriza esa llamada concreta.',
              style: TextStyle(
                color: visual.textMuted,
                fontSize: 11,
                height: 1.3,
              ),
            ),
            if (_feedback != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _feedback!,
                  style: TextStyle(
                    color: _feedback!.contains('copiado')
                        ? visual.success
                        : visual.resolvedColors.error,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
