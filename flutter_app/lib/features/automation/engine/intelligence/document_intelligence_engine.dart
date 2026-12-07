import 'dart:convert';
import 'dart:io';

import '../../data/media/document_data_analyzer.dart';
import '../../data/media/message_document_reader.dart';
import '../business/proposals/pdf_text_extraction_service.dart';
import 'document_intelligence_report.dart';
import 'document_linguistic_profiler.dart';
import 'logic_reasoning_engine.dart';
import 'math_expression_evaluator.dart';
import 'ooxml_document_reader.dart';
import 'scanner/generic_document_extractor.dart';

export 'document_intelligence_report.dart';

/// QUÉ HACE: Motor unificado de escaneo e inteligencia documental local.
/// CÓMO FUNCIONA: Lee archivos (PDF, imágenes vía ML Kit OCR, OOXML o texto),
///   clasifica y extrae campos estructurados mediante `DocumentExtractorRegistry`
///   y complementa con análisis de datos, lingüística, lógica y matemática.
/// POR QUÉ EXISTE: Centraliza el pipeline documental con inyección de dependencias
///   (DIP) y sin depender de servicios externos para la lectura inicial.
final class DocumentIntelligenceEngine {
  DocumentIntelligenceEngine({
    MessageDocumentReader? documentReader,
    DocumentExtractorRegistry? extractorRegistry,
  }) : _documentReader = documentReader ?? MessageDocumentReader(),
       _extractorRegistry = extractorRegistry ?? DocumentExtractorRegistry();

  final MessageDocumentReader _documentReader;
  final DocumentExtractorRegistry _extractorRegistry;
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

  /// Ejecuta OCR directo sobre las imágenes de cada página escaneada en alta resolución.
  Future<DocumentIntelligenceReport> analyzePageImages(
    List<String> imagePaths, {
    required String sourceName,
  }) async {
    final chunks = <String>[];
    for (var i = 0; i < imagePaths.length; i++) {
      final raw = await _documentReader.read(imagePaths[i], image: true);
      final text = '${raw['text'] ?? raw['ocrText'] ?? ''}'.trim();
      if (text.isNotEmpty) {
        chunks.add(imagePaths.length > 1 ? '--- Página ${i + 1} ---\n$text' : text);
      }
    }
    return analyzeText(chunks.join('\n\n'), sourceName: sourceName, ocrUsed: true);
  }

  /// Analiza texto crudo ya extraído de cualquier documento.
  DocumentIntelligenceReport analyzeText(
    String text, {
    String sourceName = 'Documento',
    bool ocrUsed = false,
  }) {
    final clean = text.trim();
    final structured = _extractorRegistry.process(clean);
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
      structuredData: structured,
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
