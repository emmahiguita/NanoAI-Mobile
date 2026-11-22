import 'dart:convert';
import 'dart:io';

import '../../data/media/document_data_analyzer.dart';
import '../../data/media/message_document_reader.dart';
import '../business/proposals/pdf_text_extraction_service.dart';
import 'document_linguistic_profiler.dart';
import 'logic_reasoning_engine.dart';
import 'math_expression_evaluator.dart';
import 'ooxml_document_reader.dart';

/// Reporte integral de escáner, análisis, lingüística, lógica, matemática y resumen.
final class DocumentIntelligenceReport {
  final String sourceName;
  final String rawText;
  final bool ocrUsed;
  final DocumentDataAnalysis dataAnalysis;
  final DocumentLinguisticProfile linguisticProfile;
  final LogicEvaluationResult logicAnalysis;
  final List<String> mathAuditFindings;
  final String executiveSummary;

  const DocumentIntelligenceReport({
    required this.sourceName,
    required this.rawText,
    required this.ocrUsed,
    required this.dataAnalysis,
    required this.linguisticProfile,
    required this.logicAnalysis,
    required this.mathAuditFindings,
    required this.executiveSummary,
  });

  String toStructuredOutput() {
    final buf = StringBuffer()
      ..writeln('=== INTELIGENCIA DOCUMENTAL: $sourceName ===')
      ..writeln('Fuente procesada: ${ocrUsed ? "PDF/Imagen con OCR" : "Texto/Datos"} (${rawText.length} caracteres).')
      ..writeln()
      ..writeln('1. RESUMEN EJECUTIVO')
      ..writeln(executiveSummary)
      ..writeln()
      ..writeln('2. ANÁLISIS LINGÜÍSTICO')
      ..writeln(linguisticProfile.toSummaryBlock())
      ..writeln()
      ..writeln('3. ANÁLISIS DE DATOS Y ESTRUCTURA')
      ..writeln(dataAnalysis.toPromptSummary(documentName: sourceName))
      ..writeln()
      ..writeln('4. ANÁLISIS LÓGICO Y NORMATIVO')
      ..writeln(logicAnalysis.summary);
    for (final rule in logicAnalysis.rulesDetected.take(8)) {
      buf.writeln('  - $rule');
    }
    for (final c in logicAnalysis.contradictions) {
      buf.writeln('  [ALERTA] $c');
    }
    if (mathAuditFindings.isNotEmpty) {
      buf.writeln('\n5. AUDITORÍA MATEMÁTICA');
      for (final f in mathAuditFindings) {
        buf.writeln('  - $f');
      }
    }
    return buf.toString().trim();
  }
}

/// Motor unificado que conecta escáner (PDF/OCR/texto), análisis estructural,
/// perfil lingüístico, auditoría matemática, razonamiento lógico y resumen.
final class DocumentIntelligenceEngine {
  DocumentIntelligenceEngine({MessageDocumentReader? documentReader})
    : _documentReader = documentReader ?? MessageDocumentReader();

  final MessageDocumentReader _documentReader;
  static const _linguistics = DocumentLinguisticProfiler();
  static const _logic = LogicReasoningEngine();
  static const _math = MathExpressionEvaluator();
  static const _ooxml = OoxmlDocumentReader();

  static const _imageExts = {'.png', '.jpg', '.jpeg', '.webp', '.bmp', '.heic'};
  static const _textExts = {
    '.txt', '.md', '.csv', '.tsv', '.json', '.xml', '.yaml', '.yml', '.log',
  };

  /// Escanea y analiza un archivo local (PDF, imagen con OCR o texto/datos).
  Future<DocumentIntelligenceReport> analyzeFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw FileSystemException('Archivo no encontrado para análisis', path);
    }
    final name = path.split(RegExp(r'[/\\]')).last;
    final lower = path.toLowerCase();
    var ocrUsed = false;
    var extracted = '';

    if (lower.endsWith('.pdf')) {
      final raw = await _documentReader.read(path, image: false);
      final pages = (raw['pages'] as List? ?? const []).whereType<Map>();
      final lines = <String>[];
      for (final p in pages) {
        if (p['ocr'] == true) ocrUsed = true;
        final text = '${p['text'] ?? ''}'.trim();
        if (text.isNotEmpty) lines.add(text);
      }
      if (raw['partial'] == true && !ocrUsed) {
        try {
          final allPages = await const PdfTextExtractionService().extractPages(path);
          if (allPages.length > lines.length) {
            lines
              ..clear()
              ..addAll(allPages.map((p) => p.text.trim()).where((t) => t.isNotEmpty));
          }
        } catch (_) {}
      }
      extracted = lines.join('\n\n');
    } else if (_imageExts.any(lower.endsWith)) {
      ocrUsed = true;
      final raw = await _documentReader.read(path, image: true);
      extracted = '${raw['text'] ?? raw['ocrText'] ?? ''}'.trim();
    } else if (OoxmlDocumentReader.isOoxmlPath(lower)) {
      extracted = await _ooxml.extractText(path);
    } else if (_textExts.any(lower.endsWith)) {
      final bytes = await file.openRead(0, 524288).fold<List<int>>(
        <int>[],
        (acc, chunk) => acc..addAll(chunk),
      );
      extracted = utf8.decode(bytes, allowMalformed: true).trim();
    } else {
      throw UnsupportedError('Formato no soportado por el lector local: $name');
    }

    return analyzeText(extracted, sourceName: name, ocrUsed: ocrUsed);
  }

  /// Analiza texto crudo ya extraído de cualquier documento.
  DocumentIntelligenceReport analyzeText(
    String text, {
    String sourceName = 'Documento',
    bool ocrUsed = false,
  }) {
    final clean = text.trim();
    final data = DocumentDataAnalyzer.analyze(clean, documentName: sourceName);
    final ling = _linguistics.profile(clean);
    final logic = _logic.analyzeText(clean);
    final mathFindings = _math.auditDocumentNumbers(clean);
    final summary = summarizeText(clean, maxSentences: 5);

    return DocumentIntelligenceReport(
      sourceName: sourceName,
      rawText: clean,
      ocrUsed: ocrUsed,
      dataAnalysis: data,
      linguisticProfile: ling,
      logicAnalysis: logic,
      mathAuditFindings: mathFindings,
      executiveSummary: summary,
    );
  }

  /// Resumen extractivo determinista basado en densidad informativa por oración.
  String summarizeText(String text, {int maxSentences = 5}) {
    final clean = text.trim();
    if (clean.isEmpty) return 'Documento sin contenido legible para resumir.';
    final sentences = clean
        .split(RegExp(r'(?<=[.!?])\s+|\n+'))
        .map((s) => s.trim())
        .where((s) => s.length >= 20)
        .toList();
    if (sentences.isEmpty) return clean;
    if (sentences.length <= maxSentences) return sentences.join(' ');

    final scored = <({int idx, String text, int score})>[];
    for (var i = 0; i < sentences.length; i++) {
      final s = sentences[i];
      var score = 0;
      if (i == 0 || i == sentences.length - 1) score += 3;
      if (RegExp(r'\d').hasMatch(s)) score += 2;
      if (RegExp(r'\b(total|conclusión|objetivo|resultado|debe|importante|resumen)\b',
              caseSensitive: false)
          .hasMatch(s)) {
        score += 3;
      }
      if (s.length >= 45 && s.length <= 220) score += 2;
      scored.add((idx: i, text: s, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final picked = scored.take(maxSentences).toList()
      ..sort((a, b) => a.idx.compareTo(b.idx));
    return picked.map((e) => e.text).join('\n- ');
  }
}
