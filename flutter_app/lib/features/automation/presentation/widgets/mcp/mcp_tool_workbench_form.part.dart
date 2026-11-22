part of 'mcp_tool_test_dialog.dart';

/// Formulario guiado por esquema JSON y conmutador opcional de JSON avanzado.
extension _McpToolWorkbenchForm on _McpToolWorkbenchDialogState {
  void _toggleAdvancedJson(bool nextAdvanced) {
    if (nextAdvanced == _advancedJson) return;
    if (nextAdvanced) {
      final collected = _collectFormArgs(_fields, _textCtrls, _boolValues);
      if (collected.args != null) {
        _argsController.text =
            const JsonEncoder.withIndent('  ').convert(collected.args);
      }
    } else {
      _syncJsonIntoForm(_argsController.text);
    }
    _updateView(() {
      _advancedJson = nextAdvanced;
      _jsonError = null;
    });
  }

  void _syncJsonIntoForm(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final f in _fields) {
        if (!decoded.containsKey(f.name)) continue;
        final val = decoded[f.name];
        if (f.type == 'boolean') {
          _boolValues[f.name] = val == true;
        } else if (val is List || val is Map) {
          _textCtrls[f.name]?.text = jsonEncode(val);
        } else if (val != null) {
          _textCtrls[f.name]?.text = val.toString();
        }
      }
    } on Object {
      // Conserva valores actuales si el JSON editado estaba incompleto.
    }
  }

  BoxDecoration _boxDecor(AutomationVisualPalette visual) => BoxDecoration(
    color: visual.inputFill,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: visual.cardBorder),
  );

  /// Construye la sección de argumentos: controles nativos o JSON opcional.
  Widget _buildArgumentsSection(AutomationVisualPalette visual) {
    if (_fields.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: _boxDecor(visual),
        child: Text(
          'Esta herramienta no requiere argumentos de entrada.',
          style: TextStyle(color: visual.textMuted, fontSize: 12),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Parámetros de entrada',
                style: TextStyle(
                  color: visual.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ChoiceChip(
              label: const Text('JSON avanzado'),
              selected: _advancedJson,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              selectedColor: visual.accentSoft,
              backgroundColor: visual.inputFill,
              side: BorderSide(color: visual.cardBorder),
              labelStyle: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _advancedJson ? visual.accent : visual.textMuted,
              ),
              onSelected: _running ? null : _toggleAdvancedJson,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_advancedJson)
          TextField(
            controller: _argsController,
            maxLines: 7,
            minLines: 4,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 11.5,
              color: visual.text,
            ),
            decoration: InputDecoration(
              labelText: 'Payload JSON',
              errorText: _jsonError,
              filled: true,
              fillColor: visual.inputFill,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          )
        else ...[
          for (final field in _fields) ...[
            _buildFieldControl(field, visual),
            const SizedBox(height: 8),
          ],
          if (_jsonError != null)
            Text(
              _jsonError!,
              style: TextStyle(
                color: visual.resolvedColors.error,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildFieldControl(
    _SchemaFieldSpec field,
    AutomationVisualPalette visual,
  ) {
    if (field.type == 'boolean') {
      return Container(
        decoration: _boxDecor(visual),
        child: SwitchListTile.adaptive(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          value: _boolValues[field.name] ?? false,
          onChanged: _running
              ? null
              : (v) => _updateView(() {
                  _boolValues[field.name] = v;
                  _jsonError = null;
                }),
          title: Text(
            '${field.name}${field.required ? " *" : ""}',
            style: TextStyle(
              color: visual.text,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            field.description.isNotEmpty ? field.description : 'Sí / No',
            style: TextStyle(color: visual.textMuted, fontSize: 11),
          ),
        ),
      );
    }

    final keyboard = switch (field.type) {
      'integer' => TextInputType.number,
      'number' => const TextInputType.numberWithOptions(decimal: true),
      _ => TextInputType.text,
    };
    return TextField(
      controller: _textCtrls[field.name],
      enabled: !_running,
      keyboardType: keyboard,
      style: TextStyle(color: visual.text, fontSize: 12.5),
      decoration: InputDecoration(
        isDense: true,
        labelText: '${field.name}${field.required ? " *" : ""}',
        helperText: field.description.isNotEmpty
            ? field.description
            : _spanishFieldTypeHint(field.type),
        helperMaxLines: 2,
        filled: true,
        fillColor: visual.inputFill,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
