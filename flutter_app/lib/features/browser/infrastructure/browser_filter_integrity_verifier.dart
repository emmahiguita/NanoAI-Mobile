import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Resultado verificado de integridad para una generación completa de listas de filtros.
class FilterIntegrityManifest {
  final int schema;
  final Map<String, String> hashes;
  final Map<String, String> versions;
  final String manifestSha256;

  const FilterIntegrityManifest({
    required this.schema,
    required this.hashes,
    required this.versions,
    required this.manifestSha256,
  });

  Map<String, dynamic> toJson() => {
        'schema': schema,
        'hashes': hashes,
        'versions': versions,
        'manifestSha256': manifestSha256,
      };
}

/// Verificador criptográfico y estructural de listas EasyList/EasyPrivacy.
///
/// QUÉ HACE:
/// - Valida cabecera Adblock Plus, tamaño acotado y ausencia de HTML/scripts inyectados.
/// - Detecta reglas de envenenamiento (`@@||*`, `@@|http`) que anularían el bloqueador.
/// - Verifica monotonicidad de `! Version: YYYYMMDDHHMM` para bloquear ataques de downgrade.
/// - Genera y valida hashes `SHA-256` por lista y `manifestSha256` en disco contra manipulación.
///
/// CÓMO SE CONECTA:
/// - Consumido por `BrowserFilterStore` en `read()`, `download()` y `save()`.
abstract final class BrowserFilterIntegrityVerifier {
  static const int currentSchema = 2;
  static const int maxBytes = 8 * 1024 * 1024;

  static final RegExp _versionRegex = RegExp(r'^! Version:\s*(\d{10,14})', multiLine: true);
  static final RegExp _poisonRuleRegex = RegExp(
    r'^(?:@@\|\|\*\^?$|@@\|https?:\/\/\*?$|@@\*\s*$)',
    multiLine: true,
    caseSensitive: false,
  );

  /// Valida sintaxis, ausencia de HTML/inyección y ausencia de reglas envenenadas.
  static bool isStructurallyValid(String text) {
    if (!text.startsWith('[Adblock Plus ')) return false;
    if (text.length <= 10000 || text.length > maxBytes) return false;
    if (!text.contains('\n! Title: Easy')) return false;
    final lowerHead = text.substring(0, text.length < 4096 ? text.length : 4096).toLowerCase();
    if (lowerHead.contains('<html') ||
        lowerHead.contains('<!doctype') ||
        lowerHead.contains('<script')) {
      return false;
    }
    if (_poisonRuleRegex.hasMatch(text)) return false;
    return text.split('\n').length > 1000;
  }

  /// Extrae la marca numérica `! Version:` (ej. `202611181200`) o vacío si no existe.
  static String extractVersion(String text) =>
      _versionRegex.firstMatch(text)?.group(1) ?? '';

  /// Verifica que la nueva descarga no sea un downgrade respecto a las versiones previas.
  static bool isMonotonicUpgrade({
    required Map<String, String> incomingLists,
    required Map<String, String> previousVersions,
  }) {
    for (final entry in incomingLists.entries) {
      final prev = previousVersions[entry.key] ?? '';
      final next = extractVersion(entry.value);
      if (prev.isNotEmpty && next.isNotEmpty && next.compareTo(prev) < 0) {
        return false;
      }
    }
    return true;
  }

  /// Calcula SHA-256 por lista y el hash consolidado del manifiesto.
  static FilterIntegrityManifest buildManifest(Map<String, String> lists) {
    final sortedKeys = lists.keys.toList()..sort();
    final hashes = <String, String>{};
    final versions = <String, String>{};
    final manifestBuffer = StringBuffer('nano-filters-v$currentSchema:');

    for (final key in sortedKeys) {
      final content = lists[key] ?? '';
      final digest = sha256.convert(utf8.encode(content)).toString();
      final version = extractVersion(content);
      hashes[key] = digest;
      versions[key] = version;
      manifestBuffer.write('$key=$digest@$version;');
    }

    final manifestSha =
        sha256.convert(utf8.encode(manifestBuffer.toString())).toString();
    return FilterIntegrityManifest(
      schema: currentSchema,
      hashes: hashes,
      versions: versions,
      manifestSha256: manifestSha,
    );
  }

  /// Verifica integridad completa del JSON persistido en disco (`schema == 2`).
  static bool verifyStoredPayload(
    Map<dynamic, dynamic> data,
    List<String> expectedNames,
  ) {
    final schema = data['schema'];
    final lists = <String, String>{};
    for (final name in expectedNames) {
      final value = data[name];
      if (value is! String || !isStructurallyValid(value)) return false;
      lists[name] = value;
    }
    // Compatibilidad hacia atrás con caché schema 1 antes del próximo refresco.
    if (schema == 1) return true;
    if (schema != currentSchema) return false;

    final storedHashes = data['hashes'];
    final storedManifest = data['manifestSha256'];
    if (storedHashes is! Map || storedManifest is! String) return false;

    final computed = buildManifest(lists);
    if (computed.manifestSha256 != storedManifest) return false;
    for (final name in expectedNames) {
      if (storedHashes[name]?.toString() != computed.hashes[name]) return false;
    }
    return true;
  }
}
