part of 'mcp_tool_test_dialog.dart';

/// Especificación tipada de un parámetro extraído del contrato JSON Schema.
class _SchemaFieldSpec {
  const _SchemaFieldSpec({
    required this.name,
    required this.type,
    required this.description,
    required this.required,
  });

  final String name;
  final String type;
  final String description;
  final bool required;
}

/// Extrae campos ordenados (requeridos primero) sin exponer JSON crudo.
List<_SchemaFieldSpec> _parseSchemaFields(Map<String, Object?> schema) {
  final props = schema['properties'];
  if (props is! Map || props.isEmpty) return const [];
  final requiredSet = schema['required'] is List
      ? (schema['required'] as List).whereType<String>().toSet()
      : const <String>{};
  final keys = [
    for (final k in requiredSet)
      if (props.containsKey(k)) k,
    for (final k in props.keys.map((e) => e.toString()))
      if (!requiredSet.contains(k)) k,
  ];
  return [
    for (final key in keys.take(12))
      _SchemaFieldSpec(
        name: key,
        type: (props[key] is Map ? (props[key] as Map)['type'] : null)
                ?.toString() ??
            'string',
        description: (props[key] is Map
                    ? (props[key] as Map)['description']
                    : null)
                ?.toString()
                .trim() ??
            '',
        required: requiredSet.contains(key),
      ),
  ];
}

Map<String, Object?> _buildSchemaTemplate(List<_SchemaFieldSpec> fields) => {
  for (final f in fields)
    f.name: switch (f.type) {
      'integer' => 0,
      'number' => 0.0,
      'boolean' => false,
      'array' => const <Object?>[],
      'object' => const <String, Object?>{},
      _ => '',
    },
};

/// Resuelve argumentos finales desde JSON avanzado o desde los campos tipados.
({Map<String, Object?>? args, String? error}) _resolveWorkbenchArgs({
  required bool advancedJson,
  required String rawJson,
  required List<_SchemaFieldSpec> fields,
  required Map<String, TextEditingController> textCtrls,
  required Map<String, bool> boolValues,
}) {
  if (!advancedJson) {
    return fields.isEmpty
        ? (args: const <String, Object?>{}, error: null)
        : _collectFormArgs(fields, textCtrls, boolValues);
  }
  final raw = rawJson.trim();
  if (raw.isEmpty) return (args: const <String, Object?>{}, error: null);
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return (args: null, error: 'El payload debe ser un objeto JSON.');
    }
    return (args: decoded.map((k, v) => MapEntry(k.toString(), v)), error: null);
  } on Object {
    return (args: null, error: 'JSON inválido; revisa sintaxis.');
  }
}

/// Convierte y valida los controles del formulario nativo en argumentos MCP tipados.
({Map<String, Object?>? args, String? error}) _collectFormArgs(
  List<_SchemaFieldSpec> fields,
  Map<String, TextEditingController> textCtrls,
  Map<String, bool> boolValues,
) {
  final out = <String, Object?>{};
  for (final f in fields) {
    if (f.type == 'boolean') {
      out[f.name] = boolValues[f.name] ?? false;
      continue;
    }
    final raw = textCtrls[f.name]?.text.trim() ?? '';
    if (raw.isEmpty) {
      if (f.required) return (args: null, error: 'Falta "${f.name}".');
      continue;
    }
    if (f.type == 'integer' || f.type == 'number') {
      final parsed =
          f.type == 'integer' ? int.tryParse(raw) : double.tryParse(raw);
      if (parsed == null) return (args: null, error: '"${f.name}" inválido.');
      out[f.name] = parsed;
    } else if (f.type == 'array' || f.type == 'object') {
      try {
        final dec = jsonDecode(raw);
        final ok = (f.type == 'array' && dec is List) ||
            (f.type == 'object' && dec is Map);
        if (!ok) return (args: null, error: 'Formato inválido en "${f.name}".');
        out[f.name] = dec;
      } on Object {
        return (args: null, error: 'JSON inválido en "${f.name}".');
      }
    } else {
      out[f.name] = raw;
    }
  }
  return (args: out, error: null);
}

String _spanishFieldTypeHint(String type) => switch (type) {
  'integer' => 'Número entero',
  'number' => 'Número decimal',
  'boolean' => 'Sí / No',
  'array' => 'Lista, ej. ["a", "b"]',
  'object' => 'Objeto, ej. {"clave": 1}',
  _ => 'Texto',
};

/// Tarjeta de resultado real del despachador con botón explícito de confirmación.
class _McpToolOutcomeCard extends StatelessWidget {
  const _McpToolOutcomeCard({
    required this.outcome,
    required this.elapsedMs,
    required this.running,
    required this.visual,
    required this.onConfirm,
  });

  final ToolOutcome outcome;
  final int? elapsedMs;
  final bool running;
  final AutomationVisualPalette visual;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = visual.resolvedColors;
    final color = outcome.needsConfirmation
        ? colors.warning
        : outcome.executionFailed
        ? colors.error
        : visual.success;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: visual.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${outcome.verdict.name.toUpperCase()} · ${outcome.executionStatus.name}'
            '${elapsedMs != null ? " · ${elapsedMs}ms" : ""}',
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          SelectableText(
            outcome.feedback,
            style: TextStyle(color: visual.text, fontSize: 11.5, height: 1.35),
          ),
          if (outcome.needsConfirmation && outcome.pendingCall != null) ...[
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: running ? null : onConfirm,
              child: const Text('Confirmar ejecución protegida'),
            ),
          ],
        ],
      ),
    );
  }
}
