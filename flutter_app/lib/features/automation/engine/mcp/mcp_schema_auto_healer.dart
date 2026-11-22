/// Auto-curación determinista fail-closed de argumentos frente a JSON Schema MCP.
///
/// Alinea claves `camelCase`/`snake_case`/`kebab-case` de forma unívoca y
/// aplica coerción escalar sin pérdida antes de [McpSchemaValidator].
/// Nunca inventa argumentos requeridos ni filtra valores en la bitácora.
library;

/// Resultado de normalizar argumentos de entrada según el esquema de la herramienta.
class McpSchemaHealResult {
  const McpSchemaHealResult({
    required this.arguments,
    required this.repairs,
  });

  final Map<String, Object?> arguments;
  final List<String> repairs;
}

/// Reparador puro y determinista de argumentos MCP; no omite la validación formal.
abstract final class McpSchemaAutoHealer {
  static final RegExp _nonAlnum = RegExp(r'[^a-z0-9]');

  /// Normaliza claves equivalentes y tipos escalares declarados en [schema].
  static McpSchemaHealResult heal(
    Map<String, Object?> schema,
    Map<String, Object?> arguments,
  ) {
    final rawProps = schema['properties'];
    if (rawProps is! Map || rawProps.isEmpty) {
      return McpSchemaHealResult(
        arguments: Map<String, Object?>.unmodifiable(arguments),
        repairs: const [],
      );
    }

    final properties = <String, Map<Object?, Object?>>{};
    for (final entry in rawProps.entries) {
      final key = entry.key.toString();
      if (entry.value is Map) {
        properties[key] = entry.value as Map<Object?, Object?>;
      } else {
        properties[key] = const {};
      }
    }

    final normalizedLookup = _buildUniqueLookup(properties.keys);
    final healed = <String, Object?>{};
    final repairs = <String>[];

    // Primera pasada: preservar claves canónicas exactamente como llegaron.
    for (final entry in arguments.entries) {
      if (properties.containsKey(entry.key)) {
        healed[entry.key] = entry.value;
      }
    }

    // Segunda pasada: alinear claves no exactas solo cuando la correspondencia es 1-a-1.
    for (final entry in arguments.entries) {
      if (properties.containsKey(entry.key)) continue;
      final norm = _normalizeKey(entry.key);
      final canonical = normalizedLookup[norm];
      if (canonical != null && !healed.containsKey(canonical)) {
        healed[canonical] = entry.value;
        repairs.add('${entry.key}->$canonical');
      } else {
        healed[entry.key] = entry.value;
      }
    }

    // Tercera pasada: coerción escalar estricta sin pérdida sobre claves declaradas.
    for (final key in healed.keys.toList(growable: false)) {
      final propSchema = properties[key];
      if (propSchema == null) continue;
      final targetType = _extractScalarType(propSchema['type']);
      if (targetType == null) continue;
      final original = healed[key];
      final coerced = _coerceScalar(original, targetType);
      if (coerced != null) {
        healed[key] = coerced;
        repairs.add('$key:coerced->$targetType');
      }
    }

    return McpSchemaHealResult(
      arguments: Map<String, Object?>.unmodifiable(healed),
      repairs: List<String>.unmodifiable(repairs),
    );
  }

  // Si dos propiedades colisionan al normalizar, anulamos la entrada para no adivinar.
  static Map<String, String?> _buildUniqueLookup(Iterable<String> keys) {
    final map = <String, String?>{};
    for (final key in keys) {
      final norm = _normalizeKey(key);
      if (norm.isEmpty) continue;
      if (map.containsKey(norm)) {
        map[norm] = null;
      } else {
        map[norm] = key;
      }
    }
    return map;
  }

  static String _normalizeKey(String key) =>
      key.toLowerCase().replaceAll(_nonAlnum, '');

  static String? _extractScalarType(Object? rawType) {
    const supported = {'integer', 'number', 'boolean', 'string'};
    if (rawType is String && supported.contains(rawType)) {
      return rawType;
    }
    if (rawType is List) {
      for (final item in rawType) {
        if (item is String && supported.contains(item)) {
          return item;
        }
      }
    }
    return null;
  }

  /// Devuelve el valor convertido solo si hubo cambio de tipo y ninguna pérdida de dato.
  static Object? _coerceScalar(Object? value, String targetType) {
    if (value == null) return null;
    switch (targetType) {
      case 'integer':
        if (value is int) return null;
        if (value is String) return int.tryParse(value.trim());
        if (value is double && value.isFinite && value == value.truncateToDouble()) {
          return value.toInt();
        }
        return null;
      case 'number':
        if (value is num) return null;
        if (value is String) {
          final parsed = double.tryParse(value.trim());
          return (parsed != null && parsed.isFinite) ? parsed : null;
        }
        return null;
      case 'boolean':
        if (value is bool) return null;
        if (value is String) {
          final normalized = value.trim().toLowerCase();
          if (normalized == 'true' || normalized == '1') return true;
          if (normalized == 'false' || normalized == '0') return false;
        }
        return null;
      case 'string':
        if (value is String) return null;
        if (value is num || value is bool) return value.toString();
        return null;
      default:
        return null;
    }
  }
}
