// nano_qa_report_sheet.dart — Pantalla completa Estudio QA (Pasos, Scripts e Historial).
//
// QUÉ HACE:
// Provee un módulo de pantalla completa (`Scaffold` + `SafeArea`) para escanear flujos
// de cualquier app Android, administrar la biblioteca de scripts guardados, editar pasos
// visualmente, ejecutar pruebas y consultar el historial persistente PASS/FAIL.
//
// CÓMO FUNCIONA:
// Usa [LayoutBuilder] para adaptarse a vertical (pestañas `Pasos / Scripts / Historial`)
// y horizontal (`width >= 680`: panel izquierdo de control/biblioteca y panel derecho de
// pasos en tiempo real) aprovechando 100% del viewport sin overflows.
//
// POR QUÉ EXISTE:
// Reemplaza el modal reducido por un estudio QA profesional de pantalla completa (< 195 líneas).
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/services/pdf_report_service.dart';
import '../../../../core/services/voice/voice_app_lifecycle_controller.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../engine/testing/nano_accessibility_qa_driver.dart';
import '../../engine/testing/nano_flow_scanner.dart';
import '../../engine/testing/nano_internal_qa_runner.dart';
import '../../engine/testing/nano_ios_wda_qa_driver.dart';
import '../../engine/testing/nano_overlay_qa_bridge.dart';
import '../../engine/testing/nano_qa_builtin_suites.dart';
import '../../engine/testing/nano_qa_csv_runner.dart';
import '../../engine/testing/nano_qa_driver_factory.dart';
import '../../engine/testing/nano_qa_history_store.dart';
import '../../engine/testing/nano_qa_recorder_bridge.dart';
import '../../engine/testing/nano_qa_report_formatter.dart';
import '../../engine/testing/nano_qa_script_generator.dart';
import '../../engine/testing/nano_qa_script_parser.dart';
import '../../engine/testing/nano_qa_step_runner.dart';
import '../../engine/testing/nano_qa_suite_store.dart';
import 'nano_qa_app_picker.dart';
import 'nano_qa_ios_bridge_bar.dart';
import 'nano_qa_step_editor_dialog.dart';

part 'nano_qa_report_actions.part.dart';
part 'nano_qa_report_csv.part.dart';
part 'nano_qa_report_header.part.dart';
part 'nano_qa_report_helpers.part.dart';
part 'nano_qa_report_history.part.dart';
part 'nano_qa_report_io.part.dart';
part 'nano_qa_report_layout.part.dart';
part 'nano_qa_report_list.part.dart';
part 'nano_qa_report_manage.part.dart';
part 'nano_qa_report_tabs.part.dart';

class NanoQaReportSheet extends StatefulWidget {
  const NanoQaReportSheet({
    super.key,
    required this.initialSuiteName,
    required this.initialAllPassed,
    required this.initialResults,
  });

  final String initialSuiteName;
  final bool initialAllPassed;
  final List<NanoQaStepResult> initialResults;

  /// Abre el módulo Estudio QA a pantalla completa sobre el navegador raíz.
  static Future<void> show(
    BuildContext context, {
    String suiteName = 'Auditoría Nano Mobile',
    bool allPassed = true,
    List<NanoQaStepResult> results = const [],
  }) => _openQaReportWindow(
    context,
    suiteName: suiteName,
    allPassed: allPassed,
    results: results,
  );

  @override
  State<NanoQaReportSheet> createState() => _NanoQaReportSheetState();
}

class _NanoQaReportSheetState extends State<NanoQaReportSheet> with WidgetsBindingObserver {
  late String _suiteName = widget.initialSuiteName;
  late bool _allPassed = widget.initialAllPassed;
  late List<NanoQaStepResult> _results = widget.initialResults;
  List<NanoQaStep> _pendingScriptSteps = const [];
  List<NanoQaSavedSuite> _savedSuites = const [];
  List<NanoQaRunRecord> _runHistory = const [];
  final Map<String, String> _scriptVariables = <String, String>{};
  int _tabIndex = 0;
  bool _busy = false;
  bool _isPreview = false;
  bool _needsAccessibility = false;
  bool _needsOverlay = false;
  bool _isRecording = false;
  bool _continueOnFailure = false;
  bool _cancelRequested = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkCompletedRecording();
      _syncOverlayPermission();
      _syncRecordingStatus();
    }
  }

  void _applyState(VoidCallback fn) => setState(fn);

  Future<void> _runExport(Future<void> Function() task, String okMsg) async {
    if (_busy || _results.isEmpty) return;
    setState(() => _busy = true);
    try {
      await task();
      if (mounted) setState(() => _statusMsg = okMsg);
    } catch (e) {
      if (mounted) setState(() => _statusMsg = 'Error al exportar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final passed = _results.where((r) => r.passed).length;
    final totalMs = _results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (NanoQaDriverFactory.isDesktopHost)
          NanoQaIosBridgeBar(onStatusMessage: (m) => setState(() => _statusMsg = m)),
        _QaSuiteControlCard(
          suiteName: _suiteName,
          isPreview: _isPreview,
          passedCount: passed,
          totalCount: _results.length,
          totalMs: totalMs,
          busy: _busy,
          statusMsg: _statusMsg,
          needsAccessibility: _needsAccessibility,
          needsOverlay: _needsOverlay,
          isRecording: _isRecording,
          onScanApp: _scanAndGenerateScript,
          onRecordFlow: _recordFlowAction,
          onStopRecording: _stopRecordingAction,
          onRunScript: _runScriptAction,
          onStopRun: () => setState(() {
            _cancelRequested = true;
            _statusMsg = 'Deteniendo ejecución…';
          }),
          onEditSteps: _editStepsAction,
          onImportJson: _importJson,
          onOpenAccessibility: () => NanoRuntimeApi.instance.openAccessibilitySettings(),
          onOpenOverlay: () => NanoQaRecorderBridge.openOverlaySettings(),
        ),
      ],
    );

    return Scaffold(
      appBar: _buildQaStudioAppBar(
        context: context,
        allPassed: _allPassed,
        isPreview: _isPreview,
        totalCount: _results.length,
        busy: _busy,
        continueOnFailure: _continueOnFailure,
        onExportAction: _handleExportAction,
        verdict: NanoQaResultJudge.evaluate(_results, requireAssertion: true).verdict,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, box) => box.maxWidth >= 680
              ? _buildLandscapeWorkspace(controls)
              : _buildPortraitWorkspace(controls),
        ),
      ),
    );
  }
}
