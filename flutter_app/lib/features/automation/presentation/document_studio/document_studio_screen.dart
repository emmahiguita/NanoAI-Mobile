import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../chat/domain/camera_capture_backend.dart';
import '../../engine/intelligence/document_intelligence_engine.dart';
import '../../engine/intelligence/scanner/document_scanner_contracts.dart';
import '../../engine/intelligence/scanner/document_structured_exporter.dart';
import '../../engine/intelligence/scanner/expense_splitter_service.dart';
import '../../engine/intelligence/scanner/generic_document_extractor.dart';
import 'document_editable_text_card.dart';
import 'document_expense_splitter_card.dart';
import 'document_library_saver.dart';
import 'document_receipt_editor_card.dart';
import 'document_scan_overlay_card.dart';
import 'document_studio_tools_panel.dart';
import 'document_studio_widgets.dart';

/// QUÉ HACE: Pantalla principal de Document Intelligence Studio: captura con cámara
///   o importación de archivos, animación real de escaneo OCR, extracción estructurada,
///   edición de ítems, división de gastos, RAG, lógica/matemática y exportación JSON/CSV/PDF.
/// CÓMO FUNCIONA: Orquesta `DocumentIntelligenceEngine` + `AndroidCameraCaptureBackend`
///   con soporte adaptable en 2 columnas horizontal y protección `Overlay.wrap`.
/// POR QUÉ EXISTE: Reúne el flujo completo de escaneo documental inteligente en una
///   interfaz Material 3 Expressive sin código simulado ni dependencias externas.
class DocumentStudioScreen extends StatefulWidget {
  const DocumentStudioScreen({super.key});

  @override
  State<DocumentStudioScreen> createState() => _DocumentStudioScreenState();
}

class _DocumentStudioScreenState extends State<DocumentStudioScreen> {
  final _engine = DocumentIntelligenceEngine();
  final _registry = DocumentExtractorRegistry();
  final _camera = const AndroidCameraCaptureBackend();
  final _exporter = const LocalDocumentExporter();
  final _librarySaver = const DocumentLibrarySaver();

  final _queryCtrl = TextEditingController();
  final _calcCtrl = TextEditingController();
  final _textCtrl = TextEditingController();

  DocumentIntelligenceReport? _report;
  ExpenseSplitSummary? _splitSummary;
  String? _lastPath;
  String? _previewPath;
  String _scanStage = 'Listo para escanear';
  String? _queryOutput;
  String? _calcOutput;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _queryCtrl.dispose();
    _calcCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _runBusy(String errPrefix, Future<void> Function() task, {String? stage}) async {
    setState(() {
      _busy = true;
      _error = null;
      if (stage != null) _scanStage = stage;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => _error = '$errPrefix$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _captureWith(Future<CapturedPhoto?> Function() fn, String stage, String err, String cancel) =>
      _runBusy(err, () async {
        final cap = await fn();
        if (cap != null) {
          await _analyzePath(cap.path, previewPath: cap.previewImagePath, pagePaths: cap.pagePaths, sourceName: cap.name);
        } else if (mounted) {
          setState(() => _scanStage = _report != null
              ? 'Escaneo completado: ${_report!.structuredData.classification.kind.label}'
              : cancel);
        }
      }, stage: stage);

  Future<void> _scanWithDocumentScanner() => _captureWith(_camera.scanDocument, 'Abriendo escáner documental...', 'Error en escáner: ', 'Escaneo cancelado o no disponible');
  Future<void> _captureFromCamera() => _captureWith(_camera.capturePhoto, 'Abriendo cámara Android...', 'Error en cámara: ', 'Captura cancelada o cámara no disponible');

  Future<void> _pickAndAnalyze() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'xlsx', 'pptx', 'csv', 'tsv', 'json', 'txt', 'md', 'png', 'jpg', 'jpeg'],
    );
    final path = res?.files.single.path;
    if (path != null) await _analyzePath(path);
  }

  Future<void> _analyzePath(String path, {String? previewPath, List<String> pagePaths = const [], String? sourceName}) async {
    setState(() {
      _busy = true;
      _error = null;
      _queryOutput = null;
      _splitSummary = null;
      _lastPath = path;
      _previewPath = previewPath ?? path;
      _scanStage = pagePaths.length > 1 ? 'Leyendo ${pagePaths.length} páginas en alta resolución...' : 'Escaneando con ML Kit OCR / PDF local...';
    });
    try {
      final report = pagePaths.isNotEmpty
          ? await _engine.analyzePageImages(pagePaths, sourceName: sourceName ?? path.split(RegExp(r'[/\\]')).last)
          : await _engine.analyzeFile(path);
      if (mounted) {
        setState(() {
          _report = report;
          _textCtrl.text = organizeScannedText(report.rawText);
          _scanStage = 'Escaneo completado: ${report.structuredData.classification.kind.label}';
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = '$e'; _scanStage = 'Error al procesar documento'; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _updateStructured(StructuredDocumentData updated) {
    final r = _report;
    if (r == null) return;
    setState(() => _report = r.copyWith(structuredData: _registry.revalidate(updated)));
  }

  Future<void> _saveToLibrary() async {
    final r = _report;
    if (r == null || _busy) return;
    await _runBusy('Error guardando en Biblioteca: ', () async {
      final folder = await _librarySaver.promptAndSave(context, report: r, sourcePath: _lastPath, editedText: _textCtrl.text);
      if (folder != null && mounted) setState(() => _scanStage = 'Guardado en Biblioteca ($folder)');
    });
  }

  Future<void> _shareExport(Future<String> Function(DocumentIntelligenceReport r) buildPath) async {
    final r = _report;
    if (r == null) return;
    await _runBusy('Error exportando: ', () async => SharePlus.instance.share(ShareParams(files: [XFile(await buildPath(r))])));
  }

  void _runRagQuery() {
    final r = _report, q = _queryCtrl.text.trim();
    if (r != null && q.isNotEmpty) setState(() => _queryOutput = runDocumentRagQuery(r, q));
  }

  void _runMathOrLogic() {
    final input = _calcCtrl.text.trim();
    if (input.isNotEmpty) setState(() => _calcOutput = runDocumentMathOrLogic(input));
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    return DocumentStudioShell(
      leftColumn: [
        DocumentStudioCaptureBar(busy: _busy, error: _error, onScanPro: _scanWithDocumentScanner, onCamera: _captureFromCamera, onPickFile: _pickAndAnalyze),
        const SizedBox(height: 12),
        if (_busy || _lastPath != null)
          DocumentScanOverlayCard(scanning: _busy, statusLabel: _scanStage, filePath: _previewPath ?? _lastPath),
      ],
      rightColumn: [
        if (r != null) ...[
          DocumentReceiptEditorCard(
            data: r.structuredData, busy: _busy, onDataChanged: _updateStructured,
            onExportJson: () => _shareExport((rep) async => (await _exporter.exportJson(rep.structuredData, baseName: rep.sourceName, splitSummary: _splitSummary)).path),
            onExportCsv: () => _shareExport((rep) async => (await _exporter.exportCsv(rep.structuredData, baseName: rep.sourceName, splitSummary: _splitSummary)).path),
            onExportPdf: () => _shareExport((rep) => _librarySaver.exportFaithfulPdfPath(rep, editedText: _textCtrl.text)),
            onSaveToLibrary: _saveToLibrary,
          ),
          DocumentEditableTextCard(
            controller: _textCtrl,
            busy: _busy,
            onExportDocx: () => _shareExport((rep) async => (await _exporter.exportDocx(_textCtrl.text, baseName: rep.sourceName, data: rep.structuredData)).path),
            onExportPdf: () => _shareExport((rep) => _librarySaver.exportFaithfulPdfPath(rep, editedText: _textCtrl.text)),
            onExportTxt: () => _shareExport((rep) async => (await _exporter.exportPlainText(_textCtrl.text, baseName: rep.sourceName, ext: 'txt')).path),
            onExportMd: () => _shareExport((rep) async => (await _exporter.exportPlainText(_textCtrl.text, baseName: rep.sourceName, ext: 'md')).path),
          ),
          if (r.structuredData.isFinancial || r.structuredData.items.isNotEmpty)
            DocumentExpenseSplitterCard(data: r.structuredData, onSummaryChanged: (s) => _splitSummary = s),
          DocumentStudioToolsPanel(
            report: r, queryCtrl: _queryCtrl, calcCtrl: _calcCtrl,
            queryOutput: _queryOutput, calcOutput: _calcOutput,
            onRunRag: _runRagQuery, onRunMathOrLogic: _runMathOrLogic,
          ),
        ],
      ],
    );
  }
}
