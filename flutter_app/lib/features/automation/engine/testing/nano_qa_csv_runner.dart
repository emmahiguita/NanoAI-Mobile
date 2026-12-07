// nano_qa_csv_runner.dart — Ejecutor Data-Driven (CSV -> variables `{{columna}}`) para Estudio QA.
//
// QUÉ HACE:
// Parsea un archivo `.csv` con cabecera (hasta 50 filas acotadas para proteger memoria) y ejecuta
// una suite [List<NanoQaStep>] una vez por fila inyectando cada columna como variable `{{col}}`.
//
// CÓMO FUNCIONA:
// Soporta comas y comillas dobles estándar RFC-4180, cancelación cooperativa entre filas y genera
// una lista consolidada de [NanoQaStepResult] por caso de prueba para el visor y reportes PDF/JSON.
//
// POR QUÉ EXISTE:
// Incorpora Data-Driven Testing estilo Katalon Studio sin dependencias externas (< 125 líneas, SRP).
library;

import 'nano_qa_step_runner.dart';

abstract final class NanoQaCsvRunner {
  static const int maxRows = 50;

  /// Parsea texto CSV con primera línea de cabeceras y devuelve filas como mapas `columna -> valor`.
  static List<Map<String, String>> parseCsv(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length < 2) {
      throw const FormatException('El CSV debe incluir fila de cabeceras y al menos 1 fila de datos.');
    }
    final headers = _splitRow(lines.first).map((h) => h.trim()).toList();
    if (headers.isEmpty || headers.every((h) => h.isEmpty)) {
      throw const FormatException('Cabeceras CSV vacías o inválidas.');
    }
    final rows = <Map<String, String>>[];
    for (var i = 1; i < lines.length && rows.length < maxRows; i++) {
      final cols = _splitRow(lines[i]);
      final map = <String, String>{};
      for (var c = 0; c < headers.length; c++) {
        final key = headers[c];
        if (key.isEmpty) continue;
        map[key] = c < cols.length ? cols[c].trim() : '';
      }
      rows.add(map);
    }
    return rows;
  }

  /// Ejecuta [steps] una vez por cada fila de [rows] y consolida métricas y resultados.
  static Future<({bool allPassed, List<NanoQaStepResult> results})> runDataset({
    required NanoQaDriver driver,
    required List<NanoQaStep> steps,
    required List<Map<String, String>> rows,
    bool stopOnFailure = false,
    bool Function()? isCancelled,
    void Function(int rowIndex, int totalRows)? onRowProgress,
  }) async {
    final runner = NanoQaStepRunner(driver);
    final consolidated = <NanoQaStepResult>[];
    var allPassed = true;

    for (var r = 0; r < rows.length; r++) {
      if (isCancelled?.call() == true) {
        allPassed = false;
        break;
      }
      onRowProgress?.call(r + 1, rows.length);
      final outcome = await runner.runScript(
        steps,
        stopOnFailure: true,
        variables: rows[r],
        isCancelled: isCancelled,
      );
      final passed = outcome.results.where((e) => e.passed).length;
      final totalMs = outcome.results.fold<int>(0, (acc, e) => acc + e.elapsedMs);
      final failedDetail = outcome.results
          .where((e) => !e.passed)
          .map((e) => 'paso ${e.index}: ${e.detail}')
          .join('; ');
      final preview = rows[r].entries.take(2).map((e) => '${e.key}=${e.value}').join(', ');
      consolidated.add(
        NanoQaStepResult(
          index: r + 1,
          step: NanoQaStep(
            action: NanoQaAction.callSuite,
            target: 'Fila ${r + 1} ($preview)',
          ),
          passed: outcome.allPassed,
          elapsedMs: totalMs,
          detail: outcome.allPassed
              ? '$passed/${outcome.results.length} pasos PASS ($preview)'
              : 'FAIL ($preview) · $failedDetail',
          evidencePath: outcome.results
              .map((e) => e.evidencePath)
              .whereType<String>()
              .lastOrNull,
        ),
      );
      if (!outcome.allPassed) {
        allPassed = false;
        if (stopOnFailure) break;
      }
    }
    return (allPassed: allPassed, results: consolidated);
  }

  static List<String> _splitRow(String line) {
    final out = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString());
    return out;
  }
}
