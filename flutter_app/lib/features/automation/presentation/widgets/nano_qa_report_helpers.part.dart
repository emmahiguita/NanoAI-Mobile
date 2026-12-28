part of 'nano_qa_report_sheet.dart';

// nano_qa_report_helpers.part.dart — Funciones puras y apertura del módulo Estudio QA.
//
// QUÉ HACE:
// Provee los conversores de pasos/informes (`parseQaReportSteps`, `buildPreviewQaSteps`), el
// selector de archivo `.json` (`_pickQaJsonFile`) y la ruta raíz `_openQaReportWindow`.
//
// CÓMO FUNCIONA:
// Opera como funciones puras desacopladas del estado mutable de `NanoQaReportSheet`.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_report_actions.part.dart` por debajo de 170 líneas (SRP).

/// Convierte los mapas JSON validados (`nano.qa.report.v1`) en lista tipada de resultados.
List<NanoQaStepResult> parseQaReportSteps(Map<String, dynamic> parsed) {
  final imported = <NanoQaStepResult>[];
  for (final item in (parsed['results'] as List).whereType<Map>()) {
    final action = NanoQaAction.values.firstWhere(
      (a) => a.name == (item['action'] ?? 'snapshot').toString(),
      orElse: () => NanoQaAction.snapshot,
    );
    imported.add(
      NanoQaStepResult(
        index: (item['index'] as num?)?.toInt() ?? (imported.length + 1),
        step: NanoQaStep(
          action: action,
          target: (item['target'] ?? '').toString(),
          value: (item['value'] ?? '').toString(),
        ),
        passed: item['passed'] == true,
        elapsedMs: (item['elapsedMs'] as num?)?.toInt() ?? 0,
        detail: (item['detail'] ?? '').toString(),
        evidencePath: item['evidencePath']?.toString(),
      ),
    );
  }
  return imported;
}

/// Construye filas de vista previa antes de ejecutar los pasos QA.
List<NanoQaStepResult> buildPreviewQaSteps(List<NanoQaStep> steps, {int totalMs = 0}) => [
  for (var i = 0; i < steps.length; i++)
    NanoQaStepResult(
      index: i + 1,
      step: steps[i],
      passed: true,
      elapsedMs: i == 0 ? totalMs : 0,
      detail:
          '${steps[i].action.name}(${steps[i].target.isNotEmpty ? steps[i].target : steps[i].value})',
    ),
];

/// Abre el selector nativo para elegir un archivo `.json` de script o informe QA.
Future<String?> _pickQaJsonFile() async {
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  final path = picked?.files.single.path;
  return (path == null || path.isEmpty) ? null : path;
}

/// Abre el módulo Estudio QA a pantalla completa sobre el navegador raíz.
Future<void> _openQaReportWindow(
  BuildContext context, {
  required String suiteName,
  required bool allPassed,
  required List<NanoQaStepResult> results,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => NanoQaReportSheet(
      initialSuiteName: suiteName,
      initialAllPassed: allPassed,
      initialResults: results,
    ),
  ),
);

/// Inicialización y sincronización de biblioteca, historial y permiso de HUD en Estudio QA.
extension _NanoQaReportSheetBoot on _NanoQaReportSheetState {
  Future<void> _syncOverlayPermission() async {
    final granted = await NanoQaRecorderBridge.hasOverlayPermission();
    if (mounted && _needsOverlay != !granted) {
      _applyState(() => _needsOverlay = !granted);
    }
  }

  Future<void> _syncRecordingStatus() async {
    final active = await NanoQaRecorderBridge.isRecording();
    if (mounted && _isRecording != active) {
      _applyState(() => _isRecording = active);
    }
  }

  Future<void> _initData() async {
    await _refreshLibraryAndHistory();
    await _syncOverlayPermission();
    await _syncRecordingStatus();
    if (_results.isEmpty) await _restoreLastSuite();
  }

  Future<void> _refreshLibraryAndHistory() async {
    final suites = await NanoQaSuiteStore.listAll();
    final history = await NanoQaHistoryStore.listAll();
    if (!mounted) return;
    _applyState(() {
      _savedSuites = suites;
      _runHistory = history;
    });
  }

  /// Carga una lista de pasos en vista previa y limpia advertencias de permisos previas.
  void _applyPreviewSuite(String suiteName, List<NanoQaStep> steps, String msg) {
    _applyState(() {
      _suiteName = suiteName;
      _allPassed = true;
      _isPreview = true;
      _tabIndex = 0;
      _needsAccessibility = false;
      _pendingScriptSteps = steps;
      _results = buildPreviewQaSteps(steps);
      _statusMsg = msg;
    });
  }

  Future<void> _restoreLastSuite() async {
    final last = await NanoQaSuiteStore.loadLast();
    if (!mounted || _results.isNotEmpty) return;
    final suite = last ?? (
      suiteName: NanoQaBuiltinSuites.all.first.suiteName,
      steps: NanoQaBuiltinSuites.all.first.steps,
    );
    _applyState(() {
      _suiteName = suite.suiteName;
      _isPreview = true;
      _pendingScriptSteps = suite.steps;
      _results = buildPreviewQaSteps(suite.steps);
      _statusMsg = last != null
          ? 'Última suite restaurada (${suite.steps.length} pasos).'
          : 'Prueba lista (${suite.steps.length} pasos). Cambia o ejecuta en 1 toque.';
    });
  }
}

/// Solicita un nombre de suite QA liberando el [TextEditingController] al cerrar el diálogo.
Future<String?> _promptSuiteName(
  BuildContext context, {
  required String title,
  required String initial,
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nombre del script', isDense: true),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          child: const Text('Aceptar'),
        ),
      ],
    ),
  ).whenComplete(ctrl.dispose);
}
