// bot_security_report_pdf.dart — Calificador determinista y exportador PDF ejecutivo de auditorías.
// QUÉ HACE: Evalúa salidas reales de auditoría defensiva para asignar nota (A+ a F), genera
//   recomendaciones concretas de remediación y exporta un informe PDF con hash SHA-256.
// CÓMO FUNCIONA: Analiza hallazgos verificados ([WARN], TLS, HSTS, CSP, SPF/DMARC) sin inventar
//   datos y usa `package:pdf` + `package:printing` para compartir el documento nativamente.
// POR QUÉ EXISTE: Convierte salidas técnicas en entregables ejecutivos profesionales (< 200L).
library;

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_execution_result.dart';
import 'bot_security_drift.dart';

/// Evaluación determinista derivada exclusivamente de la salida real observada.
final class SecurityAuditAssessment {
  final String grade;
  final int warningCount;
  final List<String> remediations;
  final String sha256Hex;

  const SecurityAuditAssessment({
    required this.grade,
    required this.warningCount,
    required this.remediations,
    required this.sha256Hex,
  });
}

/// Motor de evaluación de postura y generación de reportes PDF ejecutivos.
abstract final class BotSecurityReportPdf {
  /// Solo califica ejecuciones completas; conserva evidencia y avisos de las parciales.
  static SecurityAuditAssessment assess(String rawOutput, {bool completed = true}) {
    final lower = rawOutput.toLowerCase();
    final warns = RegExp(r'\[warn\]|\[high\]|\[crit\]|expirado|error', caseSensitive: false)
        .allMatches(rawOutput)
        .length;
    final fixes = <String>[];

    if (lower.contains('strict-transport-security') && lower.contains('falta hsts')) {
      fixes.add(
        'HSTS: agrega `Strict-Transport-Security: max-age=31536000; includeSubDomains; preload`.',
      );
    }
    if (lower.contains('content-security-policy') && lower.contains('sin cabecera csp')) {
      fixes.add(
        'CSP: define `Content-Security-Policy: default-src \'self\'; object-src \'none\'; frame-ancestors \'none\'`.',
      );
    }
    if (lower.contains('x-frame-options') && lower.contains('sin protección')) {
      fixes.add('Anti-Clickjacking: agrega `X-Frame-Options: DENY` o `frame-ancestors`.');
    }
    if (lower.contains('x-content-type-options')) {
      fixes.add('MIME Sniffing: configura `X-Content-Type-Options: nosniff`.');
    }
    if (lower.contains('dmarc:') && !lower.contains('v=dmarc1')) {
      fixes.add('Correo (DMARC): publica registro TXT en `_dmarc.<dominio>` con `v=DMARC1; p=quarantine;`.');
    }
    if (lower.contains('spf/txt:') && !lower.contains('v=spf1')) {
      fixes.add('Correo (SPF): publica registro TXT `v=spf1 -all` (o los servidores autorizados).');
    }
    if (fixes.isEmpty) {
      fixes.add('Revisar manualmente la evidencia adjunta y validar contra tu línea base OWASP.');
    }

    final grade = switch (warns) {
      0 => 'A+',
      1 => 'A',
      2 => 'B',
      3 || 4 => 'C',
      5 || 6 => 'D',
      _ => 'F',
    };
    return SecurityAuditAssessment(
      grade: completed ? grade : 'N/A',
      warningCount: warns,
      remediations: fixes,
      sha256Hex: sha256.convert(utf8.encode(rawOutput)).toString(),
    );
  }

  /// Exporta el estado, la nota aplicable y la huella de la evidencia en JSON.
  static String buildCanonicalJson({
    required BotDefinition bot,
    required String target,
    required BotExecutionResult res,
  }) {
    final a = assess(res.responseMessage, completed: res.isSuccess);
    return const JsonEncoder.withIndent('  ').convert({
      'schemaVersion': '1.0',
      'jobId': res.eventId,
      'botId': bot.id,
      'target': target,
      'layer': BotSecurityDrift.classifyLayer(res.responseMessage),
      'status': res.isSuccess ? 'completed' : 'failed',
      'durationMs': res.executionDurationMs,
      'tools': res.executedTools,
      'grade': a.grade,
      'warningCount': a.warningCount,
      'remediations': a.remediations,
      'limitations': 'Análisis local no intrusivo en Android sin root; resultados basados solo en evidencia observada.',
      'resultSha256': a.sha256Hex,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Muestra la nota en Markdown solo cuando la ejecución aportó evidencia completa.
  static String formatMarkdownReport(BotDefinition bot, BotExecutionResult res) {
    final a = assess(res.responseMessage, completed: res.isSuccess);
    return '# Reporte · ${bot.name}\n'
        '- **Schema:** 1.0 · **Job:** `${res.eventId}` · **Nota:** ${a.grade}\n'
        '- **Latencia:** ${res.executionDurationMs} ms · **SHA-256:** `${a.sha256Hex.substring(0, 16)}`\n'
        '- **Herramientas:** ${res.executedTools.isEmpty ? 'ninguna' : res.executedTools.join(', ')}\n\n'
        '```\n${res.responseMessage}\n```\n';
  }

  /// Exporta la evidencia a PDF respetando el estado de éxito del ejecutor.
  static Future<void> generateAndSharePdf({
    required BotDefinition bot,
    required String target,
    required BotExecutionResult result,
  }) async {
    final assessment = assess(result.responseMessage, completed: result.isSuccess);
    final doc = pw.Document();
    final nowIso = DateTime.now().toIso8601String();
    final safeEvidence = result.responseMessage.length > 3500
        ? '${result.responseMessage.substring(0, 3500)}\n... (evidencia recortada)'
        : result.responseMessage;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Informe de Auditoria Defensiva · Nano AI',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text('Agente: ${bot.name}  |  Objetivo: $target', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Fecha: $nowIso  |  Latencia: ${result.executionDurationMs} ms', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 1.5),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Text(
                  'Nota ${assessment.grade}',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Huella SHA-256 de evidencia: ${assessment.sha256Hex}',
            style: const pw.TextStyle(fontSize: 8),
          ),
          pw.Divider(),
          pw.Text('Plan de Remediacion Priorizado', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          for (final fix in assessment.remediations)
            pw.Bullet(text: fix, style: const pw.TextStyle(fontSize: 9.5)),
          pw.SizedBox(height: 12),
          pw.Text('Evidencia Verificada', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            color: PdfColors.grey100,
            child: pw.Text(safeEvidence, style: const pw.TextStyle(fontSize: 8.5)),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'nano_auditoria_${target.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.pdf',
    );
  }
}
