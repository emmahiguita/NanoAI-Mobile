import 'dart:convert';

/// Caso de reemplazo de texto compartido por el diagnóstico Android y el PC.
final class TextKeywordCase {
  const TextKeywordCase._({
    required this.id,
    required this.packages,
    required this.field,
    required this.reset,
    required this.initialText,
    required this.text,
    required this.timeout,
  });

  final String id;
  final Set<String> packages;
  final String field;
  final String reset;
  final String initialText;
  final String text;
  final Duration timeout;

  /// Valida destinos y preserva el valor exacto, incluidos espacios y Unicode.
  factory TextKeywordCase.decode(String source) {
    final data = jsonDecode(source);
    if (data is! Map<String, dynamic> ||
        data['version'] is! int ||
        data['version'] != 1) {
      throw const FormatException('Versión de caso incompatible.');
    }
    final id = data['id'];
    final packages = data['packages'];
    final field = data['field'];
    final reset = data['reset'];
    final initial = data['initialText'];
    final text = data['text'];
    final timeout = data['timeoutMs'];
    final identifier = RegExp(r'^[a-z][a-z0-9_]*$');
    final appId = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$');
    if (id is! String ||
        !identifier.hasMatch(id) ||
        packages is! List ||
        packages.isEmpty ||
        !packages.every((p) => p is String && appId.hasMatch(p)) ||
        field is! String ||
        !identifier.hasMatch(field) ||
        reset is! String ||
        !identifier.hasMatch(reset) ||
        field == reset ||
        initial is! String ||
        text is! String ||
        initial == text ||
        timeout is! int ||
        timeout < 500 ||
        timeout > 10000) {
      throw const FormatException('Caso de escritura inválido.');
    }
    return TextKeywordCase._(
      id: id,
      packages: Set.unmodifiable(packages.cast<String>()),
      field: field,
      reset: reset,
      initialText: initial,
      text: text,
      timeout: Duration(milliseconds: timeout),
    );
  }

  /// Califica el id con el paquete autorizado de la variante instalada.
  String resourceId(String packageName, String name) {
    if (!packages.contains(packageName)) {
      throw const FormatException('Paquete fuera del caso.');
    }
    return '$packageName:id/$name';
  }
}
