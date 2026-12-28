part of 'nano_qa_report_sheet.dart';

// nano_qa_report_actions.part.dart — Acciones de exportación, biblioteca y edición QA.
//
// QUÉ HACE:
// Centraliza la exportación multi-formato (`PDF / JSON / Script / Markdown`), la gestión de
// biblioteca (`Scripts`), `Historial` y el escaneo de pantalla actual sobre [_NanoQaReportSheetState].
//
// CÓMO FUNCIONA:
// Extiende [_NanoQaReportSheetState] reutilizando los conversores de `nano_qa_report_helpers.part.dart`.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_report_sheet.dart` limpio y cada parte debajo de 170 líneas (SRP).

extension _NanoQaReportSheetExtraActions on _NanoQaReportSheetState {
  void _handleExportAction(String format) {
    if (format == 'run_csv') {
      _runWithCsvDataset();
      return;
    }
    if (format == 'toggle_continue') {
      _applyState(() {
        _continueOnFailure = !_continueOnFailure;
        _statusMsg = _continueOnFailure
            ? 'Modo activado: continuará ejecutando aunque falle un paso.'
            : 'Modo estándar: se detiene al primer fallo.';
      });
      return;
    }
    final steps = _pendingScriptSteps.isNotEmpty
        ? _pendingScriptSteps
        : [for (final r in _results) r.step];
    switch (format) {
      case 'pdf':
        _runExport(
          () => NanoQaReportFormatter.exportPdf(
            suiteName: _suiteName,
            allPassed: _allPassed,
            results: _results,
          ),
          'PDF listo para ver/guardar.',
        );
      case 'json':
        _runExport(
          () => NanoQaReportFormatter.exportJson(
            suiteName: _suiteName,
            allPassed: _allPassed,
            results: _results,
          ),
          'JSON de informe exportado.',
        );
      case 'jsonl':
        _runExport(
          () => NanoQaReportFormatter.exportEventsJsonl(
            suiteName: _suiteName,
            results: _results,
          ),
          'Traza append-only (.jsonl) exportada.',
        );
      case 'script':
        _runExport(
          () => NanoQaScriptGenerator.exportScriptJson(suiteName: _suiteName, steps: steps),
          'Script reutilizable (.json) exportado.',
        );
      case 'md':
        _runExport(
          () => PdfReportService.exportMarkdown(
            title: 'Informe QA · $_suiteName',
            content: NanoQaReportFormatter.toMarkdown(
              suiteName: _suiteName,
              allPassed: _allPassed,
              results: _results,
            ),
            modelName: 'NanoQA Determinista',
          ),
          'Markdown (.md) exportado.',
        );
    }
  }

  void _selectSavedSuite(NanoQaSavedSuite suite) {
    _applyState(() {
      _suiteName = suite.suiteName;
      _pendingScriptSteps = suite.steps;
      _results = buildPreviewQaSteps(suite.steps);
      _isPreview = true;
      _allPassed = true;
      _tabIndex = 0;
      _statusMsg = 'Script "${suite.suiteName}" cargado (${suite.steps.length} pasos).';
    });
  }

  Future<void> _runSavedSuite(NanoQaSavedSuite suite) async {
    _selectSavedSuite(suite);
    await _executeSteps(suite.suiteName, suite.steps);
  }

  Future<void> _editSavedSuite(NanoQaSavedSuite suite) async {
    _selectSavedSuite(suite);
    await _editStepsAction();
  }

  Future<void> _deleteSavedSuite(NanoQaSavedSuite suite) async {
    await NanoQaSuiteStore.deleteByName(suite.suiteName);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() => _statusMsg = 'Script "${suite.suiteName}" eliminado.');
  }

  Future<void> _clearRunHistory() async {
    await NanoQaHistoryStore.clear();
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() => _statusMsg = 'Historial de ejecuciones limpiado.');
  }

  Future<void> _editStepsAction() async {
    if (_busy) return;
    final currentSteps = _pendingScriptSteps.isNotEmpty
        ? _pendingScriptSteps
        : [for (final r in _results) r.step];
    final updated = await showNanoQaStepEditor(
      context,
      suiteName: _suiteName,
      initialSteps: currentSteps,
    );
    if (!mounted || updated == null) return;
    await NanoQaSuiteStore.save(suiteName: _suiteName, steps: updated);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() {
      _pendingScriptSteps = updated;
      _isPreview = true;
      _allPassed = true;
      _tabIndex = 0;
      _results = buildPreviewQaSteps(updated);
      _statusMsg = 'Suite editada (${updated.length} pasos). Toca "Ejecutar".';
    });
  }

  Future<void> _scanCurrentScreenOnly() async {
    _applyState(() {
      _busy = true;
      _statusMsg = 'Escaneando pantalla actual…';
    });
    try {
      final scan = await NanoOverlayQaBridge.scanCurrentApp(
        settleDelay: const Duration(milliseconds: 700),
      );
      if (scan.ok) {
        await NanoQaSuiteStore.save(suiteName: scan.suiteName, steps: scan.steps);
        await _refreshLibraryAndHistory();
      }
      if (!mounted) return;
      _applyState(() {
        if (scan.ok) {
          _suiteName = scan.suiteName;
          _allPassed = true;
          _isPreview = true;
          _tabIndex = 0;
          _needsAccessibility = false;
          _pendingScriptSteps = scan.steps;
          _results = buildPreviewQaSteps(scan.steps);
        } else {
          _needsAccessibility = scan.needsAccessibility;
        }
        _statusMsg = scan.ok ? '${scan.message} Toca "Ejecutar" para correrla.' : scan.message;
      });
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'Error al escanear: $e');
    } finally {
      if (mounted) _applyState(() => _busy = false);
    }
  }
}
