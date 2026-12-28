import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/providers/chat_provider.dart';
import '../../../chat/domain/camera_capture_backend.dart';
import '../../engine/intelligence/document_intelligence_engine.dart';
import '../../engine/intelligence/scanner/document_scanner_contracts.dart';
import '../../engine/intelligence/scanner/document_structured_exporter.dart';
import '../../engine/intelligence/scanner/expense_splitter_service.dart';
import '../../engine/intelligence/scanner/generic_document_extractor.dart';
import 'document_editable_text_card.dart';
import 'document_expense_splitter_card.dart';
import 'document_library_saver.dart';
import 'document_pro_workspace.dart';
import 'document_receipt_editor_card.dart';
import 'document_scan_overlay_card.dart';
import 'document_smart_actions_bar.dart';
import 'document_studio_tools_panel.dart';
import 'document_studio_widgets.dart';

/// QUÉ HACE: Pantalla de Document Intelligence Studio (escaneo ML Kit, OCR, edición,
///   envío directo al Chat, división de gastos, RAG, lógica/matemática y exportación).
/// CÓMO FUNCIONA: Orquesta `DocumentIntelligenceEngine` + `AndroidCameraCaptureBackend`
///   con soporte adaptable en 2 columnas horizontal y chips accionables de 1 toque.
class DocumentStudioScreen extends ConsumerStatefulWidget {
  const DocumentStudioScreen({super.key});

  @override
  ConsumerState<DocumentStudioScreen> createState() => _DocumentStudioScreenState();
}

class _DocumentStudioScreenState extends ConsumerState<DocumentStudioScreen> {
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
  String? _lastPath, _previewPath, _queryOutput, _calcOutput, _error;
  String _scanStage = 'Listo para escanear';
  bool _busy = false;
  int _activeTab = 0;

  @override
  void dispose() {
    _queryCtrl.dispose(); _calcCtrl.dispose(); _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _runBusy(String errPrefix, Future<void> Function() task, {String? stage}) async {
    setState(() { _busy = true; _error = null; if (stage != null) _scanStage = stage; });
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
          setState(() => _scanStage = _report != null ? 'Escaneo completado: ${_report!.structuredData.classification.kind.label}' : cancel);
        }
      }, stage: stage);

  Future<void> _scanWithDocumentScanner() => _captureWith(_camera.scanDocument, 'Abriendo escáner documental...', 'Error en escáner: ', 'Escaneo cancelado');
  Future<void> _captureFromCamera() => _captureWith(_camera.capturePhoto, 'Abriendo cámara Android...', 'Error en cámara: ', 'Captura cancelada');
  Future<void> _pickAndAnalyze() async { final p = await pickDocumentStudioFile(); if (p != null) await _analyzePath(p); }

  Future<void> _analyzePath(String path, {String? previewPath, List<String> pagePaths = const [], String? sourceName}) async {
    setState(() {
      _busy = true; _error = null; _queryOutput = null; _splitSummary = null;
      _lastPath = path; _previewPath = previewPath ?? path;
      _scanStage = pagePaths.length > 1 ? 'Leyendo ${pagePaths.length} páginas en alta resolución...' : 'Escaneando con ML Kit OCR / PDF local...';
    });
    try {
      final report = pagePaths.isNotEmpty
          ? await _engine.analyzePageImages(pagePaths, sourceName: sourceName ?? path.split(RegExp(r'[/\\]')).last)
          : await _engine.analyzeFile(path);
      if (mounted) {
        final emptyOcr = report.rawText.trim().isEmpty;
        setState(() {
          _report = report; _activeTab = 0;
          _textCtrl.text = emptyOcr ? '' : organizeScannedText(report.rawText);
          _scanStage = emptyOcr
              ? 'No se detectó texto legible. Acerca la cámara o mejora la luz.'
              : 'Escaneo completado: ${report.structuredData.classification.kind.label}';
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = '$e'; _scanStage = 'Error al procesar documento'; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _updateStructured(StructuredDocumentData updated) {
    if (_report != null) setState(() => _report = _report!.copyWith(structuredData: _registry.revalidate(updated)));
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
    if (_report != null) await _runBusy('Error exportando: ', () async => SharePlus.instance.share(ShareParams(files: [XFile(await buildPath(_report!))])));
  }

  void _sendToChat() {
    final err = attachScannedReportToChat(
      context: context, chatNotifier: ref.read(chatProvider.notifier),
      report: _report, editedText: _textCtrl.text,
    );
    if (err != null && mounted) setState(() => _error = err);
  }

  void _runRagQuery() {
    if (_report != null && _queryCtrl.text.trim().isNotEmpty) {
      setState(() => _queryOutput = runDocumentRagQuery(_report!, _queryCtrl.text.trim()));
    }
  }

  void _runMathOrLogic() {
    if (_calcCtrl.text.trim().isNotEmpty) {
      setState(() => _calcOutput = runDocumentMathOrLogic(_calcCtrl.text.trim()));
    }
  }

  void _exportByFormat(String fmt) => _shareExport(
    (rep) => buildDocumentExportPath(
      format: fmt, report: rep, editedText: _textCtrl.text,
      exporter: _exporter, librarySaver: _librarySaver, splitSummary: _splitSummary,
    ),
  );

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
          DocumentQuickActionsBar(
            busy: _busy, hasText: _textCtrl.text.trim().isNotEmpty,
            onSendToChat: _sendToChat, onCopyText: () => copyDocumentTextWithFeedback(context, _textCtrl.text),
            onSaveLibrary: _saveToLibrary, onExportFormat: _exportByFormat,
          ),
          DocumentStudioTabBar(selectedTab: _activeTab, onChanged: (t) => setState(() => _activeTab = t)),
          if (_activeTab == 0)
            DocumentEditableTextCard(
              controller: _textCtrl, busy: _busy, onSendToChat: _sendToChat,
              onExportDocx: () => _exportByFormat('docx'), onExportPdf: () => _exportByFormat('pdf'),
              onExportTxt: () => _exportByFormat('txt'), onExportMd: () => _exportByFormat('md'),
            ),
          if (_activeTab == 1) ...[
            DocumentReceiptEditorCard(
              data: r.structuredData, busy: _busy, onDataChanged: _updateStructured,
              onExportJson: () => _exportByFormat('json'), onExportCsv: () => _exportByFormat('csv'),
              onExportPdf: () => _exportByFormat('pdf'), onSaveToLibrary: _saveToLibrary,
            ),
            if (r.structuredData.isFinancial || r.structuredData.items.isNotEmpty)
              DocumentExpenseSplitterCard(data: r.structuredData, onSummaryChanged: (s) => _splitSummary = s),
          ],
          if (_activeTab == 2)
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
