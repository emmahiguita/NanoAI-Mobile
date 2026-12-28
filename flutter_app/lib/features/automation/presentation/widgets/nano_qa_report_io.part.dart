part of 'nano_qa_report_sheet.dart';

// nano_qa_report_io.part.dart — Acciones de escaneo de flujo, ejecución e importación JSON.
//
// QUÉ HACE:
// Separa la lógica de E/S ([_importJson], [_runScriptAction], [_scanAndGenerateScript])
// del árbol visual de `NanoQaReportSheet`.
//
// CÓMO FUNCIONA:
// - [_scanAndGenerateScript] abre [showNanoQaAppPicker]: si se elige una app externa,
//   lanza [NanoFlowScanner.scanApp]; si se elige pantalla actual, espera a que cierre el
//   selector para no capturar el modal y genera la suite con [NanoQaScriptGenerator].
// - [_executeSteps] corre [NanoQaStepRunner] y vuelve a NanoAI si el script abrió otra app.
// - [_importJson] admite tanto informes (`nano.qa.report.v1`) como scripts (`nano.qa.script.v1`).
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_report_sheet.dart` por debajo de 200 líneas (SRP).
extension _NanoQaReportIo on _NanoQaReportSheetState {
  Future<void> _importJson() async {
    try {
      final path = await _pickQaJsonFile();
      if (path == null) return;
      final raw = await File(path).readAsString();
      if (raw.contains('"steps"') && !raw.contains('"results"')) {
        final script = NanoQaScriptParser.parse(raw);
        await NanoQaSuiteStore.save(suiteName: script.suiteName, steps: script.steps);
        await _refreshLibraryAndHistory();
        if (!mounted) return;
        _applyPreviewSuite(
          script.suiteName,
          script.steps,
          'Script cargado (${script.steps.length} pasos). Toca "Ejecutar".',
        );
        return;
      }
      final parsed = NanoQaReportFormatter.parseImportedJson(raw);
      final imported = parseQaReportSteps(parsed);
      if (!mounted) return;
      _applyState(() {
        _suiteName = (parsed['suiteName'] ?? 'Informe importado').toString();
        _allPassed = parsed['allPassed'] == true;
        _isPreview = false;
        _needsAccessibility = false;
        _results = imported;
        _pendingScriptSteps = const [];
        _statusMsg = 'Informe importado (${imported.length} pasos).';
      });
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'No se pudo importar JSON: $e');
    }
  }

  /// Ejecuta directamente la suite escaneada en memoria o abre el selector `.json`.
  Future<void> _runScriptAction() async {
    if (_busy) return;
    if (_pendingScriptSteps.isNotEmpty || NanoQaBuiltinSuites.isBuiltin(_suiteName)) {
      await _executeSteps(_suiteName, _pendingScriptSteps);
      return;
    }
    try {
      final path = await _pickQaJsonFile();
      if (path == null) return;
      final parsed = NanoQaScriptParser.parse(await File(path).readAsString());
      await _executeSteps(parsed.suiteName, parsed.steps);
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'Error al ejecutar script: $e');
    }
  }

  Future<void> _executeSteps(String suiteName, List<NanoQaStep> steps) async {
    if (!mounted) return;
    if (NanoQaBuiltinSuites.isBuiltin(suiteName)) {
      await NanoInternalQaRunner.run(
        context,
        suiteName: suiteName,
        reopenReport: (ctx, name, passed, res) =>
            NanoQaReportSheet.show(ctx, suiteName: name, allPassed: passed, results: res),
      );
      return;
    }
    final status = await NanoQaDriverFactory.probeStatus();
    if (!status.ready) {
      if (!mounted) return;
      _applyState(() {
        _needsAccessibility = status.mode == 'android_accessibility';
        _statusMsg = status.detail;
      });
      return;
    }
    final driver = NanoQaDriverFactory.create();
    final variables = await _resolveRunVariables(steps);
    if (!mounted || variables == null) return;
    await NanoQaSuiteStore.save(suiteName: suiteName, steps: steps);
    final opensExternalApp = steps.any((s) => s.action == NanoQaAction.openApp);
    final hasOpenUrl = steps.any((s) => s.action == NanoQaAction.openUrl);
    if (hasOpenUrl && !opensExternalApp && driver is NanoAccessibilityQaDriver) {
      if (!mounted) return;
      await NanoOverlayQaBridge.runOverInternalBrowser(
        context,
        suiteName: suiteName,
        steps: steps,
        driver: driver,
        reopenReport: (ctx, name, passed, res) =>
            NanoQaReportSheet.show(ctx, suiteName: name, allPassed: passed, results: res),
      );
      return;
    }
    _applyState(() {
      _busy = true;
      _cancelRequested = false;
      _needsAccessibility = false;
      _statusMsg = 'Ejecutando "$suiteName" (${steps.length} pasos)…';
    });
    try {
      final outcome = await NanoQaStepRunner(driver).runScript(
        steps,
        stopOnFailure: !_continueOnFailure,
        variables: variables,
        isCancelled: () => _cancelRequested,
      );
      final judgment = NanoQaResultJudge.evaluate(outcome.results, requireAssertion: true);
      await NanoQaHistoryStore.record(
        suiteName: suiteName,
        allPassed: outcome.allPassed,
        passedCount: judgment.passedSteps,
        totalCount: judgment.totalSteps,
        totalMs: judgment.totalElapsedMs,
      );
      await _refreshLibraryAndHistory();
      if (!mounted) return;
      _applyState(() {
        _suiteName = suiteName;
        _allPassed = outcome.allPassed;
        _isPreview = false;
        _tabIndex = 0;
        _results = outcome.results;
        _pendingScriptSteps = steps;
        _statusMsg = judgment.reason;
      });
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'Error al ejecutar script: $e');
    } finally {
      if (opensExternalApp && Platform.isAndroid) {
        await driver.openApp(VoiceAppLifecycleController.nanoPackage);
      }
      if (driver is NanoIosWdaQaDriver) driver.dispose();
      if (mounted) _applyState(() => _busy = false);
    }
  }

  Future<void> _scanAndGenerateScript() async {
    if (_busy) return;
    final selected = await showNanoQaAppPicker(context);
    if (!mounted || selected == null) return;
    if (selected.packageName.isEmpty) return _scanCurrentScreenOnly();
    final pkg = selected.packageName;
    _applyState(() {
      _busy = true;
      _cancelRequested = false;
      _needsAccessibility = false;
      _statusMsg = 'Explorando flujo de $pkg…';
    });
    try {
      final scan = await NanoFlowScanner().scanApp(
        pkg,
        maxScreens: selected.maxScreens,
        maxActionsPerScreen: selected.maxActionsPerScreen,
        maxDuration: selected.maxDuration,
        isCancelled: () => _cancelRequested,
        onProgress: (msg) => mounted ? _applyState(() => _statusMsg = msg) : null,
      );
      if (scan.completed) {
        await NanoQaSuiteStore.save(suiteName: 'Flujo_$pkg', steps: scan.steps);
        await _refreshLibraryAndHistory();
      }
      if (!mounted) return;
      _applyState(() {
        _suiteName = 'Flujo_$pkg';
        _allPassed = scan.completed;
        _isPreview = scan.completed;
        _tabIndex = 0;
        _pendingScriptSteps = scan.completed ? scan.steps : const [];
        _needsAccessibility = !scan.completed && scan.summary.contains('Accesibilidad');
        _results = scan.completed ? buildPreviewQaSteps(scan.steps, totalMs: scan.elapsedMs) : const [];
        _statusMsg = scan.completed ? '${scan.summary} Toca "Ejecutar" para validar el flujo.' : scan.summary;
      });
    } catch (e) {
      if (mounted) _applyState(() => _statusMsg = 'Error al escanear flujo: $e');
    } finally {
      if (mounted) _applyState(() => _busy = false);
    }
  }
}
