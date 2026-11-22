import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../engine/intelligence/document_draft_composer.dart';
import '../../engine/intelligence/document_intelligence_engine.dart';
import '../../engine/intelligence/document_rag_search.dart';
import '../../engine/intelligence/logic_reasoning_engine.dart';
import '../../engine/intelligence/math_expression_evaluator.dart';
import 'document_studio_widgets.dart';

/// Estudio Documental Profesional: escáner/lectura (PDF, Office, OCR, datos),
/// análisis lingüístico, lógica, matemática determinista, RAG y exportación PDF.
class DocumentStudioScreen extends StatefulWidget {
  const DocumentStudioScreen({super.key});

  @override
  State<DocumentStudioScreen> createState() => _DocumentStudioScreenState();
}

class _DocumentStudioScreenState extends State<DocumentStudioScreen> {
  final _engine = DocumentIntelligenceEngine();
  final _composer = const DocumentDraftComposer();
  final _math = const MathExpressionEvaluator();
  final _logic = const LogicReasoningEngine();
  final _rag = const DocumentRagSearch();

  final _queryCtrl = TextEditingController();
  final _calcCtrl = TextEditingController();

  DocumentIntelligenceReport? _report;
  String? _queryOutput;
  String? _calcOutput;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _queryCtrl.dispose();
    _calcCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndAnalyze() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf', 'docx', 'xlsx', 'pptx', 'csv', 'tsv', 'json', 'txt', 'md', 'png', 'jpg', 'jpeg',
      ],
    );
    final path = res?.files.single.path;
    if (path == null) return;
    setState(() { _busy = true; _error = null; _queryOutput = null; });
    try {
      final report = await _engine.analyzeFile(path);
      if (mounted) setState(() => _report = report);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf() async {
    final r = _report;
    if (r == null) return;
    setState(() => _busy = true);
    try {
      final body = _composer.composeFromReport(r, style: DraftStyle.analyticalReport);
      final file = await _composer.exportDraftToPdf(title: 'Reporte_${r.sourceName}', body: body);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } catch (e) {
      if (mounted) setState(() => _error = 'Error exportando PDF: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _runRagQuery() {
    final r = _report;
    final q = _queryCtrl.text.trim();
    if (r == null || q.isEmpty) return;
    final hits = _rag.queryText(r.rawText, q, topK: 3);
    setState(() {
      _queryOutput = hits.isEmpty
          ? 'Sin coincidencias para "$q".'
          : hits.map((h) => '[#${h.chunkIndex} · ${h.score.toStringAsFixed(1)}]\n${h.excerpt}').join('\n\n');
    });
  }

  void _runMathOrLogic() {
    final input = _calcCtrl.text.trim();
    if (input.isEmpty) return;
    final isLogic = RegExp(r'\b(AND|OR|NOT|IMPLIES|XOR|IFF)\b|->|=>|<->|&&|\|\|').hasMatch(input);
    setState(() {
      if (isLogic) {
        final lRes = _logic.evaluateFormula(input);
        _calcOutput = lRes.truthTableRows.isEmpty
            ? lRes.summary
            : '${lRes.summary}\n${lRes.truthTableRows.join('\n')}';
      } else {
        final mRes = _math.evaluate(input);
        _calcOutput = mRes.detail.isNotEmpty ? mRes.detail : mRes.formatted;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Intelligence Studio'),
        actions: [
          if (r != null)
            IconButton(
              onPressed: _busy ? null : _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_rounded),
              tooltip: 'Exportar y compartir PDF',
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _pickAndAnalyze,
            icon: const Icon(Icons.document_scanner_rounded),
            label: Text(_busy ? 'Procesando documento...' : 'Escanear / Analizar Documento'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 14),
          DocumentStudioCard(
            title: 'Calculadora Matemática & Lógica Proposicional',
            icon: Icons.calculate_rounded,
            accent: theme.colorScheme.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _calcCtrl,
                  decoration: InputDecoration(
                    hintText: 'Ej: diff(3x^2+2x), stats(10,20,30), A IMPLIES B',
                    suffixIcon: IconButton(icon: const Icon(Icons.play_arrow_rounded), onPressed: _runMathOrLogic),
                  ),
                  onSubmitted: (_) => _runMathOrLogic(),
                ),
                if (_calcOutput != null) ...[const SizedBox(height: 8), SelectableText(_calcOutput!)],
              ],
            ),
          ),
          if (r != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                DocumentMetricPill(label: 'Idioma', value: r.linguisticProfile.detectedLanguage.toUpperCase(), color: theme.colorScheme.onSurface),
                DocumentMetricPill(label: 'Palabras', value: '${r.linguisticProfile.wordCount}', color: theme.colorScheme.onSurface),
                DocumentMetricPill(label: 'Tono', value: r.linguisticProfile.registerTone, color: theme.colorScheme.onSurface),
                DocumentMetricPill(label: 'Reglas', value: '${r.logicAnalysis.rulesDetected.length}', color: theme.colorScheme.onSurface),
              ],
            ),
            const SizedBox(height: 12),
            DocumentStudioCard(
              title: 'Consulta RAG en el Documento',
              icon: Icons.manage_search_rounded,
              accent: theme.colorScheme.onSurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _queryCtrl,
                    decoration: InputDecoration(
                      hintText: 'Pregunta sobre "${r.sourceName}"...',
                      suffixIcon: IconButton(icon: const Icon(Icons.search_rounded), onPressed: _runRagQuery),
                    ),
                    onSubmitted: (_) => _runRagQuery(),
                  ),
                  if (_queryOutput != null) ...[const SizedBox(height: 8), SelectableText(_queryOutput!)],
                ],
              ),
            ),
            DocumentStudioCard(
              title: 'Reporte Integral (${r.sourceName})',
              icon: Icons.analytics_rounded,
              accent: theme.colorScheme.onSurface,
              child: SelectableText(r.toStructuredOutput()),
            ),
          ],
        ],
      ),
    );
  }
}
