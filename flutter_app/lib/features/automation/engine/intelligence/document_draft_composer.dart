import 'dart:io';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../business/business_document_library.dart';
import 'document_intelligence_engine.dart';

/// Modos de redacción soportados por [DocumentDraftComposer].
enum DraftStyle {
  executiveSummary,
  analyticalReport,
  formalReply,
  checklist,
}

/// Redactor estructurado de documentos que genera borradores profesionales
/// y opcionalmente exporta PDFs reales en [BusinessDocumentLibrary].
final class DocumentDraftComposer {
  const DocumentDraftComposer({
    BusinessDocumentLibrary? library,
  }) : _library = library ?? const BusinessDocumentLibrary();

  final BusinessDocumentLibrary _library;

  /// Compone un borrador estructurado a partir de un reporte documental.
  String composeFromReport(
    DocumentIntelligenceReport report, {
    DraftStyle style = DraftStyle.analyticalReport,
    String? customInstruction,
  }) {
    final title = report.sourceName;
    return switch (style) {
      DraftStyle.executiveSummary => _buildExecutive(report, title),
      DraftStyle.analyticalReport => _buildAnalytical(report, title, customInstruction),
      DraftStyle.formalReply => _buildFormalReply(report, title, customInstruction),
      DraftStyle.checklist => _buildChecklist(report, title),
    };
  }

  /// Genera y guarda un PDF fiel con el texto real del documento (sin secciones analíticas).
  Future<File> exportFaithfulTextToPdf({
    required String title,
    required String text,
    String business = 'General',
    String category = 'Otros',
  }) async {
    final fontData = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final inter = pw.Font.ttf(fontData);
    final pdf = pw.Document(title: title, creator: 'NanoAI Escáner Documental');
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: pw.ThemeData.withFont(base: inter, bold: inter),
        build: (_) => [
          for (final line in lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Text(line.isEmpty ? ' ' : line, style: const pw.TextStyle(fontSize: 11)),
            ),
        ],
      ),
    );
    return _library.saveBytes(await pdf.save(), business, category, title);
  }

  /// Genera y guarda un PDF real en la biblioteca del negocio (o ruta indicada).
  Future<File> exportDraftToPdf({
    required String title,
    required String body,
    String business = 'General',
    String category = 'Reportes',
  }) async {
    final fontData = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final inter = pw.Font.ttf(fontData);
    final pdf = pw.Document(
      title: title,
      creator: 'NanoAI Document Intelligence',
    );
    final paragraphs = body
        .split('\n')
        .map((l) => l.trimRight())
        .where((l) => l.isNotEmpty)
        .toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: pw.ThemeData.withFont(base: inter, bold: inter),
        build: (_) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          for (final p in paragraphs)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Text(p, style: const pw.TextStyle(fontSize: 11)),
            ),
        ],
      ),
    );
    final bytes = await pdf.save();
    return _library.saveBytes(bytes, business, category, title);
  }

  String _buildExecutive(DocumentIntelligenceReport r, String title) {
    final buf = StringBuffer()
      ..writeln('# Resumen Ejecutivo: $title')
      ..writeln()
      ..writeln('## Síntesis Principal')
      ..writeln(r.executiveSummary)
      ..writeln()
      ..writeln('## Métricas Clave')
      ..writeln('- Palabras: ${r.linguisticProfile.wordCount} | Párrafos: ${r.linguisticProfile.paragraphCount}')
      ..writeln('- Tono/Registro: ${r.linguisticProfile.registerTone}');
    if (r.dataAnalysis.financialHighlights.isNotEmpty) {
      buf.writeln('- Cifras clave: ${r.dataAnalysis.financialHighlights.take(3).join(' ; ')}');
    }
    if (r.logicAnalysis.contradictions.isNotEmpty) {
      buf.writeln('\n## Alertas de Consistencia');
      buf.writeln(r.logicAnalysis.contradictions.join('\n'));
    }
    return buf.toString().trim();
  }

  String _buildAnalytical(
    DocumentIntelligenceReport r,
    String title,
    String? instruction,
  ) {
    final buf = StringBuffer()
      ..writeln('# Informe Analítico Integral: $title');
    if (instruction != null && instruction.trim().isNotEmpty) {
      buf.writeln('Enfoque solicitado: ${instruction.trim()}');
    }
    buf
      ..writeln()
      ..writeln(r.toStructuredOutput());
    return buf.toString().trim();
  }

  String _buildFormalReply(
    DocumentIntelligenceReport r,
    String title,
    String? instruction,
  ) {
    final buf = StringBuffer()
      ..writeln('Estimado/a,')
      ..writeln()
      ..writeln('Tras revisar el documento "$title", comparto los puntos principales:')
      ..writeln(r.executiveSummary);
    if (r.mathAuditFindings.isNotEmpty) {
      buf.writeln('\nVerificación numérica:');
      buf.writeln(r.mathAuditFindings.join('\n'));
    }
    if (r.logicAnalysis.contradictions.isNotEmpty) {
      buf.writeln('\nObservaciones a confirmar:');
      buf.writeln(r.logicAnalysis.contradictions.join('\n'));
    }
    if (instruction != null && instruction.trim().isNotEmpty) {
      buf.writeln('\nNota adicional: ${instruction.trim()}');
    }
    buf.writeln('\nQuedo atento a su confirmación.\nSaludos cordiales.');
    return buf.toString().trim();
  }

  String _buildChecklist(DocumentIntelligenceReport r, String title) {
    final buf = StringBuffer()
      ..writeln('# Lista de Verificación: $title')
      ..writeln();
    for (final rule in r.logicAnalysis.rulesDetected) {
      buf.writeln('- [ ] $rule');
    }
    for (final c in r.logicAnalysis.contradictions) {
      buf.writeln('- [!] Resolver: $c');
    }
    for (final m in r.mathAuditFindings) {
      buf.writeln('- [ ] Validar cálculo: $m');
    }
    if (r.logicAnalysis.rulesDetected.isEmpty && r.mathAuditFindings.isEmpty) {
      buf.writeln('- [ ] Revisar resumen: ${r.executiveSummary}');
    }
    return buf.toString().trim();
  }

  static DraftStyle parseStyle(String? raw) => switch (raw?.toLowerCase().trim()) {
    'executive' || 'executive_summary' || 'resumen' => DraftStyle.executiveSummary,
    'reply' || 'formal_reply' || 'respuesta' => DraftStyle.formalReply,
    'checklist' || 'lista' => DraftStyle.checklist,
    _ => DraftStyle.analyticalReport,
  };
}
