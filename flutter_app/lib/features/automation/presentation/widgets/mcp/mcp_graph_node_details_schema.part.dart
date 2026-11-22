part of 'mcp_graph_components.dart';

/// Detalles legibles en español y lista tipada de parámetros sin JSON crudo.
Widget _detailsPropertiesCard(
  Map<String, dynamic> metadata,
  AutomationVisualPalette visual,
) {
  final rows = <MapEntry<String, String>>[];
  for (final entry in metadata.entries) {
    if (entry.key == 'description' || entry.key == 'schema') continue;
    final val = entry.value;
    if (val == null || val is Map || val is List) continue;
    final text = _spanishPropertyValue(val.toString().trim());
    if (text.isEmpty) continue;
    rows.add(MapEntry(_spanishPropertyLabel(entry.key), text));
  }
  if (rows.isEmpty) return const SizedBox.shrink();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Detalles',
        style: TextStyle(
          color: visual.text,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: visual.inputFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: visual.cardBorder),
        ),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 12, thickness: 0.6, color: visual.line),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 132,
                    child: Text(
                      rows[i].key,
                      style: TextStyle(
                        color: visual.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rows[i].value,
                      style: TextStyle(
                        color: visual.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

/// Lista estructurada de parámetros de entrada de una herramienta MCP.
Widget _detailsSchemaParamsSection(
  Object? rawSchema,
  AutomationVisualPalette visual,
) {
  final schema = rawSchema is Map ? rawSchema : const <String, dynamic>{};
  final props = schema['properties'] is Map
      ? schema['properties'] as Map
      : const <String, dynamic>{};
  final requiredSet = schema['required'] is List
      ? (schema['required'] as List).map((e) => e.toString()).toSet()
      : const <String>{};

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Parámetros de entrada',
        style: TextStyle(
          color: visual.text,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      if (props.isEmpty)
        _detailsDescriptionCard('No requiere parámetros de entrada.', visual)
      else
        for (final entry in props.entries)
          _schemaParamTile(
            name: entry.key.toString(),
            def: entry.value is Map ? entry.value as Map : const {},
            isRequired: requiredSet.contains(entry.key.toString()),
            visual: visual,
          ),
    ],
  );
}

Widget _schemaParamTile({
  required String name,
  required Map def,
  required bool isRequired,
  required AutomationVisualPalette visual,
}) {
  final colors = visual.resolvedColors;
  final typeRaw = def['type']?.toString() ?? 'string';
  final desc = def['description']?.toString().trim() ?? '';
  final badgeColor = isRequired ? colors.warning : visual.textMuted;
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: visual.inputFill,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: visual.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              name,
              style: TextStyle(
                color: visual.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            _smallPill(_spanishTypeLabel(typeRaw), colors.info),
            _smallPill(isRequired ? 'Requerido' : 'Opcional', badgeColor),
          ],
        ),
        if (desc.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            desc,
            style: TextStyle(color: visual.textMuted, fontSize: 11.5, height: 1.3),
          ),
        ],
      ],
    ),
  );
}

Widget _smallPill(String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  decoration: BoxDecoration(
    color: color.withValues(alpha: 0.14),
    borderRadius: BorderRadius.circular(6),
    border: Border.all(color: color.withValues(alpha: 0.35), width: 0.7),
  ),
  child: Text(
    label,
    style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
  ),
);

String _spanishTypeLabel(String raw) => switch (raw.toLowerCase()) {
  'string' => 'Texto',
  'integer' => 'Entero',
  'number' => 'Número',
  'boolean' => 'Sí/No',
  'array' => 'Lista',
  'object' => 'Objeto',
  _ => 'Texto',
};

String _spanishPropertyValue(String raw) => switch (raw.toUpperCase()) {
  'CONNECTED' || 'CONECTADO' => 'Conectado',
  'DISCONNECTED' || 'DESCONECTADO' => 'Desconectado',
  'DESCONOCIDO' => 'Sin verificar',
  'SIN CONSULTAR' => 'Sin consultar',
  'CATÁLOGO CONSULTADO' => 'Catálogo consultado',
  'CATÁLOGO PARCIAL' => 'Catálogo parcial',
  _ => raw,
};
