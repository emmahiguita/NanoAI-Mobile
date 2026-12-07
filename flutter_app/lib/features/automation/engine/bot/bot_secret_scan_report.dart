/// Resume la cobertura y conserva solo ubicaciones, sin copiar credenciales.
final class BotSecretScanReport {
  int scanned = 0;
  int oversized = 0;
  int unreadable = 0;
  int excludedDirectories = 0;
  int outOfScope = 0;
  int matches = 0;
  final locations = <({String kind, String file, int line})>[];
  final skippedExamples = <String>[];

  /// Una lectura incompleta prevalece sobre el resultado de las expresiones.
  bool get complete => scanned > 0 && oversized == 0 && unreadable == 0;

  /// Permite a CI distinguir candidatos detectados de una revisión incompleta.
  int get exitStatus => !complete
      ? 2
      : matches > 0
      ? 1
      : 0;

  /// Cuenta todas las coincidencias y limita la evidencia visible en Studio.
  void found(String kind, String file, int line) {
    matches++;
    if (locations.length < 25) {
      locations.add((kind: kind, file: file, line: line));
    }
  }

  /// Registra una omisión recuperable y conserva ejemplos para ubicarla.
  void skipped(String file, {bool tooLarge = false}) {
    if (tooLarge) {
      oversized++;
    } else {
      unreadable++;
    }
    if (skippedExamples.length < 5) skippedExamples.add(file);
  }

  /// Serializa únicamente metadatos y las ubicaciones de los candidatos.
  Map<String, Object> toJson() => {
    'scope': 'eligible_local_utf8_files',
    'complete': complete,
    'scannedFiles': scanned,
    'oversizedFiles': oversized,
    'readErrors': unreadable,
    'excludedDirectories': excludedDirectories,
    'unsupportedEntries': outOfScope,
    'skippedExamples': skippedExamples,
    'matches': matches,
    'locations': [
      for (final item in locations)
        {'kind': item.kind, 'file': item.file, 'line': item.line},
    ],
  };

  /// Usa el prefijo de fallo que ya reconocen Studio y el registro de evidencia.
  String describe() => [
    if (!complete) '[secretos] Auditoría incompleta.',
    'ESCÁNER DE SECRETOS · $matches coincidencias de formato',
    'Archivos de texto elegibles revisados: $scanned · Directorios excluidos por regla: $excludedDirectories',
    if (outOfScope > 0)
      'Entradas fuera del filtro de texto o enlaces: $outOfScope',
    if (oversized > 0) 'Archivos de más de 512 KiB omitidos: $oversized',
    if (unreadable > 0) 'Errores de lectura: $unreadable',
    if (skippedExamples.isNotEmpty) 'Omisiones: ${skippedExamples.join(", ")}',
    for (final item in locations)
      '- [WARN] ${item.kind} · ${item.file}:${item.line}',
    if (matches > locations.length)
      'Se muestran las primeras ${locations.length} coincidencias.',
    if (matches > 0)
      'Verifica cada candidato y rota las credenciales confirmadas.',
  ].join('\n');
}
