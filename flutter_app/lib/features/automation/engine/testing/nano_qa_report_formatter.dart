// nano_qa_report_formatter.dart — Formateador y exportador profesional de informes QA.
//
// QUÉ HACE:
// Convierte los resultados de [NanoQaStepRunner] en:
// 1. Informe ejecutivo Markdown (con resumen, métricas y tabla paso a paso).
// 2. Documento JSON estructurado exportable e importable (`toJsonString` / `parseJsonReport`).
// 3. Informe PDF corporativo mediante [PdfReportService.exportReport].
//
// CÓMO FUNCIONA:
// Calcula tasa de éxito y duración total a partir de [NanoQaStepResult], genera
// Markdown limpio compatible con `PdfMarkdownWidgetsBuilder` y serializa JSON UTF-8.
//
// POR QUÉ EXISTE:
// Da salida profesional, auditable e interoperable a las pruebas QA (< 140 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/services/pdf_report_service.dart';
import 'nano_qa_step_runner.dart';

abstract final class NanoQaReportFormatter {
  /// Genera un informe ejecutivo en Markdown listo para previsualizar o exportar a PDF.
  static String toMarkdown({
    required String suiteName,
    required bool allPassed,
    required List<NanoQaStepResult> results,
    DateTime? timestamp,
  }) {
    final ts = (timestamp ?? DateTime.now()).toIso8601String();
    final judgment = NanoQaResultJudge.evaluate(results);
    final passedCount = judgment.passedSteps;
    final totalMs = judgment.totalElapsedMs;
    final statusBadge = allPassed ? judgment.verdict.label : NanoQaVerdict.failed.label;

    final buf = StringBuffer()
      ..writeln('# Informe QA — $suiteName')
      ..writeln()
      ..writeln('- **Estado general**: $statusBadge')
      ..writeln('- **Pasos aprobados**: $passedCount / ${results.length} (aserciones: ${judgment.passedAssertions}/${judgment.assertionCount})')
      ..writeln('- **Duración total**: $totalMs ms')
      ..writeln('- **Fecha**: $ts')
      ..writeln()
      ..writeln('## Detalle por paso')
      ..writeln()
      ..writeln('| # | Acción | Estado | Tiempo | Detalle |')
      ..writeln('| --- | --- | --- | --- | --- |');

    for (final r in results) {
      final st = r.passed ? 'PASS' : 'FAIL';
      final cleanDetail = r.detail.replaceAll('|', '/').replaceAll('\n', ' ');
      final tag = r.evidencePath == null ? '' : ' [PNG]';
      buf.writeln(
        '| ${r.index} | `${r.step.action.name}` | $st | ${r.elapsedMs} ms | $cleanDetail$tag |',
      );
    }
    final withEvidence = results.where((r) => (r.evidencePath ?? '').isNotEmpty).toList();
    if (withEvidence.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## Evidencia visual')
        ..writeln();
      for (final r in withEvidence) {
        buf.writeln('- **Paso ${r.index}** (`${r.step.action.name}`): `${r.evidencePath}`');
      }
    }
    return buf.toString();
  }

  /// Serializa el informe QA a JSON estructurado para CI/CD o re-importación.
  static String toJsonString({
    required String suiteName,
    required bool allPassed,
    required List<NanoQaStepResult> results,
    DateTime? timestamp,
  }) {
    final judgment = NanoQaResultJudge.evaluate(results);
    final payload = {
      'schema': 'nano.qa.report.v1',
      'suiteName': suiteName,
      'allPassed': allPassed,
      'verdict': allPassed ? judgment.verdict.wireValue : NanoQaVerdict.failed.wireValue,
      'assertionCount': judgment.assertionCount,
      'timestamp': (timestamp ?? DateTime.now()).toIso8601String(),
      'totalSteps': results.length,
      'passedSteps': results.where((r) => r.passed).length,
      'results': [
        for (final r in results)
          {
            'index': r.index,
            'action': r.step.action.name,
            'target': r.step.target,
            'value': r.step.value,
            'passed': r.passed,
            'elapsedMs': r.elapsedMs,
            'detail': r.detail,
            if (r.evidencePath != null) 'evidencePath': r.evidencePath,
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Serializa la corrida en formato append-only `events.jsonl` (estilo SoloPi).
  static String toEventsJsonl({
    required String suiteName,
    required List<NanoQaStepResult> results,
    bool requireAssertion = false,
    DateTime? timestamp,
  }) => NanoQaResultJudge.toEventsJsonl(
    suiteName: suiteName,
    results: results,
    requireAssertion: requireAssertion,
    timestamp: timestamp,
  );

  /// Importa y valida un informe QA previamente exportado en formato JSON (`nano.qa.report.v1`).
  static Map<String, dynamic> parseImportedJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['schema'] != 'nano.qa.report.v1' ||
        decoded['results'] is! List) {
      throw const FormatException('Formato de informe QA JSON no válido.');
    }
    return decoded;
  }

  /// Exporta el informe QA en PDF corporativo usando [PdfReportService].
  static Future<void> exportPdf({
    required String suiteName,
    required bool allPassed,
    required List<NanoQaStepResult> results,
  }) => PdfReportService.exportReport(
    title: 'Informe QA · $suiteName',
    content: toMarkdown(suiteName: suiteName, allPassed: allPassed, results: results),
    modelName: 'NanoQA Determinista',
  );

  /// Exporta el informe QA como archivo `.json` compartible/descargable.
  static Future<void> exportJson({
    required String suiteName,
    required bool allPassed,
    required List<NanoQaStepResult> results,
  }) async {
    final dir = await getTemporaryDirectory();
    final name = 'informe_qa_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File('${dir.path}/$name');
    await file.writeAsString(
      toJsonString(suiteName: suiteName, allPassed: allPassed, results: results),
      flush: true,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json', name: name)],
        subject: 'Informe QA · $suiteName',
      ),
    );
  }

  /// Exporta la traza append-only `events.jsonl` (estilo SoloPi) como archivo compartible.
  static Future<void> exportEventsJsonl({
    required String suiteName,
    required List<NanoQaStepResult> results,
    bool requireAssertion = false,
  }) async {
    final dir = await getTemporaryDirectory();
    final name = 'eventos_qa_${DateTime.now().millisecondsSinceEpoch}.jsonl';
    final file = File('${dir.path}/$name');
    await file.writeAsString(
      toEventsJsonl(suiteName: suiteName, results: results, requireAssertion: requireAssertion),
      flush: true,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/x-ndjson', name: name)],
        subject: 'Traza QA (JSONL) · $suiteName',
      ),
    );
  }
}
