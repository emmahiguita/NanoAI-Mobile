part of 'nano_qa_report_sheet.dart';

// nano_qa_report_layout.part.dart — Distribución adaptativa vertical/horizontal del Estudio QA.
//
// QUÉ HACE:
// Construye la vista dividida en horizontal (`width >= 680`), la barra segmentada
// de pestañas (`Pasos`, `Scripts`, `Historial`) y el enrutador de contenido activo.
//
// CÓMO FUNCIONA:
// Extiende [_NanoQaReportSheetState] para separar la composición responsive del ciclo
// de vida del estado principal sin duplicar callbacks.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_report_sheet.dart` y `nano_qa_report_header.part.dart` < 200 líneas (SRP).

PreferredSizeWidget _buildQaStudioAppBar({
  required BuildContext context,
  required bool allPassed,
  required bool isPreview,
  required int totalCount,
  required bool busy,
  required bool continueOnFailure,
  required ValueChanged<String> onExportAction,
  NanoQaVerdict? verdict,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final effective = verdict ?? (allPassed ? NanoQaVerdict.passed : NanoQaVerdict.failed);
  final (statusLabel, statusColor) = switch ((totalCount == 0, isPreview, effective)) {
    (true, _, _) => ('SIN SUITE', colors.primary),
    (_, true, _) => ('LISTO', colors.primary),
    (_, _, NanoQaVerdict.passed) => ('APROBADO', const Color(0xFF4ADE80)),
    (_, _, NanoQaVerdict.notTested) => ('SIN ASERCIONES', const Color(0xFFF59E0B)),
    (_, _, NanoQaVerdict.failed) => ('CON FALLOS', colors.error),
  };

  return AppBar(
    title: const Text('Estudio QA'),
    centerTitle: false,
    actions: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: statusColor.withValues(alpha: 0.45)),
        ),
        child: Text(
          statusLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: statusColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      PopupMenuButton<String>(
        tooltip: 'Opciones y exportación QA',
        enabled: !busy,
        onSelected: onExportAction,
        icon: const Icon(Icons.more_vert_rounded, size: 21),
        itemBuilder: (_) => [
          CheckedPopupMenuItem(
            value: 'toggle_continue',
            checked: continueOnFailure,
            child: const Text('Continuar si falla un paso'),
          ),
          PopupMenuItem(
            value: 'run_csv',
            enabled: totalCount > 0,
            child: const Text('Ejecutar con CSV (Data-Driven)'),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(value: 'pdf', enabled: totalCount > 0, child: const Text('Exportar PDF')),
          PopupMenuItem(value: 'json', enabled: totalCount > 0, child: const Text('Exportar JSON (Informe)')),
          PopupMenuItem(value: 'jsonl', enabled: totalCount > 0, child: const Text('Exportar Traza (.jsonl)')),
          PopupMenuItem(value: 'script', enabled: totalCount > 0, child: const Text('Exportar Script (.json)')),
          PopupMenuItem(value: 'md', enabled: totalCount > 0, child: const Text('Exportar Markdown (.md)')),
        ],
      ),
    ],
  );
}

extension _NanoQaStudioLayout on _NanoQaReportSheetState {
  /// Distribuye el Estudio QA en vertical respetando márgenes y pestañas.
  Widget _buildPortraitWorkspace(Widget controls) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        controls,
        const SizedBox(height: 10),
        _buildSegmentedTabs(includePasos: true),
        const SizedBox(height: 10),
        Expanded(child: _buildActiveTabContent()),
      ],
    ),
  );

  /// Distribuye el Estudio QA en 2 columnas seguras para pantallas apaisadas (sin overflow vertical).
  ///
  /// Columna izquierda: tarjeta de control envuelta en [SingleChildScrollView] para absorber
  /// alturas reducidas (`<= 360 dp`) y escalas tipográficas grandes sin desbordamiento.
  /// Columna derecha: selector completo (`Pasos / Scripts / Historial`) + lista desplazable.
  Widget _buildLandscapeWorkspace(Widget controls) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: controls,
            ),
          ),
          const VerticalDivider(width: 20),
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSegmentedTabs(includePasos: true),
                const SizedBox(height: 8),
                Expanded(child: _buildActiveTabContent()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabs({required bool includePasos, int? forcedIndex}) =>
      SegmentedButton<int>(
        showSelectedIcon: false,
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
        ),
        segments: [
          if (includePasos)
            ButtonSegment(
              value: 0,
              label: Text('Pasos (${_results.length})', maxLines: 1, softWrap: false),
            ),
          ButtonSegment(
            value: 1,
            label: Text('Scripts (${_savedSuites.length})', maxLines: 1, softWrap: false),
          ),
          ButtonSegment(
            value: 2,
            label: Text('Historial (${_runHistory.length})', maxLines: 1, softWrap: false),
          ),
        ],
        selected: {forcedIndex ?? _tabIndex},
        onSelectionChanged: (sel) => _applyState(() => _tabIndex = sel.first),
      );

  Widget _buildActiveTabContent({int? forcedIndex}) => switch (forcedIndex ?? _tabIndex) {
    1 => _QaSavedScriptsList(
      suites: _savedSuites,
      activeSuiteName: _suiteName,
      busy: _busy,
      onCreateNew: _createNewScriptAction,
      onSelect: _selectSavedSuite,
      onRun: _runSavedSuite,
      onEdit: _editSavedSuite,
      onRename: _renameSavedSuite,
      onDuplicate: _duplicateSavedSuite,
      onDelete: _deleteSavedSuite,
    ),
    2 => _QaRunHistoryList(
      records: _runHistory,
      savedSuites: _savedSuites,
      busy: _busy,
      onRerun: _runSavedSuite,
      onClear: _clearRunHistory,
    ),
    _ => _QaReportResultsList(
      results: _results,
      activeSuiteName: _suiteName,
      busy: _busy,
      onSelectBuiltin: _selectSavedSuite,
    ),
  };
}
