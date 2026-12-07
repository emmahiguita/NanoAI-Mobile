part of 'nano_qa_report_sheet.dart';

// nano_qa_report_csv.part.dart — Ejecución Data-Driven con archivo `.csv` desde Estudio QA.
//
// QUÉ HACE:
// Permite seleccionar un archivo `.csv`, validar Accesibilidad y correr la suite activa una vez
// por fila inyectando las columnas como variables `{{columna}}` mediante [NanoQaCsvRunner].
//
// CÓMO FUNCIONA:
// Usa `FilePicker` filtrado a `.csv`, delega la iteración acotada a [NanoQaCsvRunner.runDataset],
// registra la corrida en [NanoQaHistoryStore] y retorna a NanoAI al terminar.
//
// POR QUÉ EXISTE:
// Incorpora Data-Driven Testing profesional sin inflar `nano_qa_report_io.part.dart` (< 90 líneas).

extension _NanoQaReportCsvRunner on _NanoQaReportSheetState {
  Future<void> _runWithCsvDataset() async {
    if (_busy) return;
    final steps = _pendingScriptSteps.isNotEmpty
        ? _pendingScriptSteps
        : [for (final r in _results) r.step];
    if (steps.isEmpty) {
      _applyState(() => _statusMsg = 'Carga o graba un script antes de ejecutar con CSV.');
      return;
    }
    final driver = NanoAccessibilityQaDriver();
    if (!await driver.isServiceConnected()) {
      if (!mounted) return;
      _applyState(() {
        _needsAccessibility = true;
        _statusMsg = 'Accesibilidad de NanoAI está inactiva. Actívala para ejecutar CSV.';
      });
      return;
    }
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    final path = picked?.files.single.path;
    if (!mounted || path == null || path.isEmpty) return;

    final List<Map<String, String>> rows;
    try {
      rows = NanoQaCsvRunner.parseCsv(await File(path).readAsString());
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'CSV inválido: $e');
      return;
    }
    final opensExternalApp = steps.any((s) => s.action == NanoQaAction.openApp);
    _applyState(() {
      _busy = true;
      _cancelRequested = false;
      _needsAccessibility = false;
      _statusMsg = 'Ejecutando CSV (${rows.length} filas)…';
    });
    try {
      final outcome = await NanoQaCsvRunner.runDataset(
        driver: driver,
        steps: steps,
        rows: rows,
        stopOnFailure: !_continueOnFailure,
        isCancelled: () => _cancelRequested,
        onRowProgress: (i, total) =>
            mounted ? _applyState(() => _statusMsg = 'CSV fila $i/$total…') : null,
      );
      final passed = outcome.results.where((r) => r.passed).length;
      final totalMs = outcome.results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
      await NanoQaHistoryStore.record(
        suiteName: '$_suiteName (CSV)',
        allPassed: outcome.allPassed,
        passedCount: passed,
        totalCount: outcome.results.length,
        totalMs: totalMs,
      );
      await _refreshLibraryAndHistory();
      if (!mounted) return;
      _applyState(() {
        _allPassed = outcome.allPassed;
        _isPreview = false;
        _tabIndex = 0;
        _results = outcome.results;
        _statusMsg = 'CSV completado: $passed/${outcome.results.length} filas PASS.';
      });
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'Error en ejecución CSV: $e');
    } finally {
      if (opensExternalApp) await driver.openApp(VoiceAppLifecycleController.nanoPackage);
      if (mounted) _applyState(() => _busy = false);
    }
  }
}
