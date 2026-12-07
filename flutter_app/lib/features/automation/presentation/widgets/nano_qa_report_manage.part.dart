part of 'nano_qa_report_sheet.dart';

// nano_qa_report_manage.part.dart — Grabación interactiva y gestión de scripts en Estudio QA.
//
// QUÉ HACE:
// Implementa el flujo real `Grabar` (con HUD flotante nativo sobre cualquier app/APK),
// la importación automática al volver a NanoAI, y las operaciones de biblioteca
// `+ Nuevo script`, `Renombrar` y `Duplicar` suites guardadas.
//
// CÓMO FUNCIONA:
// Delega la grabación nativa a [NanoQaRecorderBridge] y persiste cada cambio en
// [NanoQaSuiteStore], liberando cualquier [TextEditingController] de diálogo al cerrar.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_report_actions.part.dart` y `nano_qa_report_sheet.dart` < 200 líneas (SRP).

extension _NanoQaReportManageActions on _NanoQaReportSheetState {
  /// Abre el selector de app e inicia la grabación real de gestos/textos del usuario.
  Future<void> _recordFlowAction() async {
    if (_busy) return;
    if (!await NanoAccessibilityQaDriver().isServiceConnected()) {
      if (!mounted) return;
      _applyState(() {
        _needsAccessibility = true;
        _statusMsg = 'Accesibilidad de NanoAI está inactiva. Actívala para grabar.';
      });
      return;
    }
    if (!mounted) return;
    final selected = await showNanoQaAppPicker(context, forRecording: true);
    if (!mounted || selected == null) return;
    if (selected.packageName.isEmpty) {
      _applyState(() => _statusMsg = 'Elige una app externa para grabar un flujo.');
      return;
    }
    final res = await NanoQaRecorderBridge.startRecording(selected.packageName);
    if (!mounted) return;
    _applyState(() {
      _needsAccessibility = false;
      _isRecording = res.ok;
      _statusMsg = res.message;
    });
  }

  /// Detiene manualmente una grabación activa e importa los pasos capturados (o cierra si hubo 0).
  Future<void> _stopRecordingAction() async {
    if (_busy) return;
    final recorded = await NanoQaRecorderBridge.consumeRecordedSuite();
    if (!mounted) return;
    if (recorded == null) {
      _applyState(() {
        _isRecording = false;
        _statusMsg = 'Grabación detenida (sin pasos capturados).';
      });
      return;
    }
    await NanoQaSuiteStore.save(suiteName: recorded.suiteName, steps: recorded.steps);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() {
      _isRecording = false;
      _suiteName = recorded.suiteName;
      _pendingScriptSteps = recorded.steps;
      _results = buildPreviewQaSteps(recorded.steps);
      _isPreview = true;
      _allPassed = true;
      _tabIndex = 0;
      _statusMsg = 'Grabación detenida e importada (${recorded.steps.length} pasos).';
    });
  }

  /// Al volver desde la app externa tras pulsar "Finalizar" en el HUD, importa el flujo grabado.
  Future<void> _checkCompletedRecording() async {
    if (_busy) return;
    if (!await NanoQaRecorderBridge.hasCompletedRecording()) return;
    final recorded = await NanoQaRecorderBridge.consumeRecordedSuite();
    if (!mounted || recorded == null) return;
    await NanoQaSuiteStore.save(suiteName: recorded.suiteName, steps: recorded.steps);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() {
      _isRecording = false;
      _suiteName = recorded.suiteName;
      _pendingScriptSteps = recorded.steps;
      _results = buildPreviewQaSteps(recorded.steps);
      _isPreview = true;
      _allPassed = true;
      _tabIndex = 0;
      _statusMsg = 'Flujo grabado importado (${recorded.steps.length} pasos). Toca "Ejecutar".';
    });
  }

  /// Crea una suite nueva desde cero pidiendo su nombre y abriendo el editor visual.
  Future<void> _createNewScriptAction() async {
    if (_busy) return;
    final name = await _promptSuiteName(context, title: 'Nuevo script QA', initial: 'Mi_Prueba_QA');
    if (!mounted || name == null || name.isEmpty) return;
    final created = await showNanoQaStepEditor(
      context,
      suiteName: name,
      initialSteps: const [NanoQaStep(action: NanoQaAction.snapshot)],
    );
    if (!mounted || created == null || created.isEmpty) return;
    await NanoQaSuiteStore.save(suiteName: name, steps: created);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() {
      _suiteName = name;
      _pendingScriptSteps = created;
      _results = buildPreviewQaSteps(created);
      _isPreview = true;
      _allPassed = true;
      _tabIndex = 0;
      _statusMsg = 'Script "$name" creado (${created.length} pasos).';
    });
  }

  /// Renombra un script existente en la biblioteca sin perder sus pasos.
  Future<void> _renameSavedSuite(NanoQaSavedSuite suite) async {
    final nextName = await _promptSuiteName(
      context,
      title: 'Renombrar script',
      initial: suite.suiteName,
    );
    if (!mounted || nextName == null || nextName.isEmpty || nextName == suite.suiteName) return;
    await NanoQaSuiteStore.deleteByName(suite.suiteName);
    await NanoQaSuiteStore.save(suiteName: nextName, steps: suite.steps);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() {
      if (_suiteName == suite.suiteName) _suiteName = nextName;
      _statusMsg = 'Script renombrado a "$nextName".';
    });
  }

  /// Duplica un script guardado con sufijo `_copia` para crear variantes rápidas.
  Future<void> _duplicateSavedSuite(NanoQaSavedSuite suite) async {
    final copyName = '${suite.suiteName}_copia';
    await NanoQaSuiteStore.save(suiteName: copyName, steps: suite.steps);
    await _refreshLibraryAndHistory();
    if (!mounted) return;
    _applyState(() => _statusMsg = 'Copia "$copyName" creada (${suite.steps.length} pasos).');
  }

  /// Si [steps] usa placeholders `{{clave}}`, solicita valores reales antes de ejecutar.
  Future<Map<String, String>?> _resolveRunVariables(List<NanoQaStep> steps) async {
    final names = NanoQaStep.extractVariableNames(steps);
    if (names.isEmpty) return const {};
    final ctrls = {for (final k in names) k: TextEditingController(text: _scriptVariables[k] ?? '')};
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Variables del script'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final k in names) ...[
                TextField(
                  controller: ctrls[k],
                  decoration: InputDecoration(labelText: '{{$k}}', isDense: true),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop({
              for (final e in ctrls.entries) e.key: e.value.text.trim(),
            }),
            child: const Text('Ejecutar'),
          ),
        ],
      ),
    ).whenComplete(() {
      for (final c in ctrls.values) {
        c.dispose();
      }
    });
    if (result != null) _scriptVariables.addAll(result);
    return result;
  }
}
