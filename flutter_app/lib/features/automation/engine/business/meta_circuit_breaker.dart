/// CircuitBreaker para Meta Cloud API y validador de TemplatePolicy.
library;

/// Evita tormentas de reintentos cuando Meta Cloud API devuelve 429 o 5xx repetidos.
abstract final class MetaCircuitBreaker {
  static const int failureThreshold = 4;
  static const Duration openCooldown = Duration(seconds: 45);

  static final Map<String, int> _failures = <String, int>{};
  static final Map<String, DateTime> _openUntil = <String, DateTime>{};

  static bool isOpen(String lineId, {DateTime? now}) {
    final until = _openUntil[lineId];
    if (until == null) return false;
    final ref = now ?? DateTime.now();
    if (ref.isBefore(until)) return true;
    _openUntil.remove(lineId);
    _failures[lineId] = 0;
    return false;
  }

  static void recordSuccess(String lineId) {
    _failures[lineId] = 0;
    _openUntil.remove(lineId);
  }

  static void recordTransientFailure(String lineId, {DateTime? now}) {
    final count = (_failures[lineId] ?? 0) + 1;
    _failures[lineId] = count;
    if (count >= failureThreshold) {
      _openUntil[lineId] = (now ?? DateTime.now()).add(openCooldown);
    }
  }
}

/// Valida que una plantilla saliente tenga nombre, idioma y parámetros resueltos.
abstract final class TemplatePolicy {
  static final _unresolvedVar = RegExp(r'\{\{[^}]+\}\}');

  static void validate({
    required String templateName,
    required String languageCode,
    List<String> parameters = const [],
  }) {
    if (templateName.trim().isEmpty) {
      throw const FormatException('La plantilla de Meta requiere nombre válido.');
    }
    if (languageCode.trim().length < 2) {
      throw const FormatException('La plantilla requiere código de idioma (ej. es).');
    }
    for (final param in parameters) {
      if (_unresolvedVar.hasMatch(param)) {
        throw const FormatException(
          'Hay variables de plantilla sin resolver antes del envío.',
        );
      }
    }
  }
}
