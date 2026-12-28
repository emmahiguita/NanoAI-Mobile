// nano_qa_html_exporter.dart — Exportador de reportes QA visuales en HTML autocontenido.
//
// QUÉ HACE:
// Genera un documento HTML limpio y compartible a partir de una ejecución de
// [NanoQaStepRunner], mostrando resumen de éxito, latencia por paso, detalle de error
// y enlace/miniatura de evidencia PNG si existe en disco.
//
// CÓMO FUNCIONA:
// Escapa estrictamente todo texto para evitar inyección HTML y codifica las capturas
// PNG locales en Base64 opcionalmente (o como ruta relativa) de forma asíncrona sin
// bloquear el hilo de UI.
//
// POR QUÉ EXISTE:
// Da a `Estudio QA` reportes de replay compartibles equiparables a Midscene.js
// sin añadir dependencias externas (< 145 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

import 'nano_qa_models.dart';

/// Generador de reportes visuales HTML para suites QA de Nano Mobile (Android e iOS).
abstract final class NanoQaHtmlExporter {
  /// Construye el HTML completo de una corrida de [suiteName] con [results].
  static Future<String> buildHtml({
    required String suiteName,
    required String platformLabel,
    required List<NanoQaStepResult> results,
    bool embedImages = true,
  }) async {
    final passedCount = results.where((r) => r.passed).length;
    final totalMs = results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
    final allOk = results.isNotEmpty && passedCount == results.length;

    final rows = StringBuffer();
    for (final r in results) {
      final badge = r.passed
          ? '<span class="ok">PASS</span>'
          : '<span class="fail">FAIL</span>';
      final imgHtml = await _renderEvidence(r.evidencePath, embedImages: embedImages);
      rows.writeln('''
      <tr>
        <td>${r.index}</td>
        <td>$badge</td>
        <td><code>${_esc(r.step.action.name)}</code></td>
        <td>${_esc(r.step.target.isNotEmpty ? r.step.target : r.step.value)}</td>
        <td>${r.elapsedMs} ms</td>
        <td>${_esc(r.detail)}$imgHtml</td>
      </tr>''');
    }

    return '''<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Nano QA — ${_esc(suiteName)}</title>
<style>
  body{font-family:system-ui,-apple-system,sans-serif;background:#0e0f12;color:#e8eaed;margin:0;padding:24px}
  .hdr{display:flex;justify-content:space-between;align-items:center;border-bottom:1px solid #2a2d35;padding-bottom:14px;margin-bottom:20px}
  .meta{color:#9aa0a6;font-size:13px}
  .ok{background:#133a24;color:#6ee7b7;padding:2px 8px;border-radius:999px;font-weight:600;font-size:12px}
  .fail{background:#3f1519;color:#fca5a5;padding:2px 8px;border-radius:999px;font-weight:600;font-size:12px}
  table{width:100%;border-collapse:collapse;font-size:13px}
  th,td{border-bottom:1px solid #23262e;padding:10px 8px;text-align:left;vertical-align:top}
  th{color:#9aa0a6;font-weight:600}
  code{background:#1b1e24;padding:2px 6px;border-radius:4px}
  img.ev{display:block;margin-top:8px;max-width:220px;border-radius:8px;border:1px solid #2f333d}
</style>
</head>
<body>
  <div class="hdr">
    <div>
      <h2 style="margin:0">${_esc(suiteName)}</h2>
      <div class="meta">Plataforma: ${_esc(platformLabel)} · Pasos: $passedCount/${results.length} · Tiempo total: $totalMs ms</div>
    </div>
    <div>${allOk ? '<span class="ok">SUITE OK</span>' : '<span class="fail">CON FALLOS</span>'}</div>
  </div>
  <table>
    <thead><tr><th>#</th><th>Estado</th><th>Acción</th><th>Objetivo</th><th>Tiempo</th><th>Detalle / Evidencia</th></tr></thead>
    <tbody>
$rows
    </tbody>
  </table>
</body>
</html>''';
  }

  /// Guarda el reporte HTML de forma atómica (`.tmp` -> `rename`) en [outputPath].
  static Future<File> writeAtomic({
    required String outputPath,
    required String html,
  }) async {
    final target = File(outputPath);
    await target.parent.create(recursive: true);
    final tmp = File('$outputPath.tmp');
    await tmp.writeAsString(html, flush: true);
    return tmp.rename(outputPath);
  }

  static Future<String> _renderEvidence(String? path, {required bool embedImages}) async {
    if (path == null || path.trim().isEmpty) return '';
    if (!embedImages) {
      return '<div class="meta">Evidencia: ${_esc(path)}</div>';
    }
    try {
      final file = File(path);
      if (!await file.exists()) return '';
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 4 * 1024 * 1024) return '';
      final b64 = base64Encode(bytes);
      return '<img class="ev" src="data:image/png;base64,$b64" alt="Evidencia QA" />';
    } catch (_) {
      return '';
    }
  }

  static String _esc(String raw) => raw
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}
