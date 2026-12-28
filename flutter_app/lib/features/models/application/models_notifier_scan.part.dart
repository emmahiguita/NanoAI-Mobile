// models_notifier_scan.part.dart — Mixin de escaneo y reconciliación para ModelsNotifier.
// QUÉ HACE: Gestiona escaneos SAF/almacenamiento completo, permisos y reconciliación con catálogo.
// CÓMO FUNCIONA: Mixin sobre StateNotifier<ModelsState> para exponer métodos de instancia sin warnings.
// POR QUÉ: Mantiene models_notifier.dart bajo el límite estricto de 199 líneas.
part of 'models_notifier.dart';

mixin _ModelsNotifierScan on StateNotifier<ModelsState> {
  ModelsScanCoordinator get _scanner;
  ModelsReconciliationService get _reconciler;
  ModelsHuggingFaceImportCoordinator get _hfCoordinator;
  set _lastDetected(List<DetectedModel>? value);
  List<DetectedModel> get _huggingFaceImports;
  Future<void> _load();

  // QUÉ HACE: Ejecuta escaneos y distingue permisos Android de errores del runtime PC.
  Future<void> scanStorage() => _runScan(_scanner.scanSaf);
  Future<void> scanStorageAll() => _runScan(_scanner.scanAll);

  Future<void> pickTreeAndScan() async =>
      (state.scanning || await _scanner.pickTree() == null)
      ? null
      : scanStorage();

  Future<void> maybeAutoScan() async {
    final tree = await _scanner.persistedTree();
    if (mounted) state = state.copyWith(treeGranted: tree != null);
    if (tree != null &&
        !state.allFilesGranted &&
        !_scanner.shouldThrottleSafScan()) {
      await scanStorage();
    }
  }

  Future<void> maybeAutoScanAll() async {
    final granted = await _scanner.hasAllFilesAccess();
    if (mounted) state = state.copyWith(allFilesGranted: granted);
    if (granted && !_scanner.shouldThrottleAllScan()) await scanStorageAll();
  }

  Future<void> requestAllFilesAccess() async {
    final granted = await _scanner.requestAllFilesAccess();
    if (mounted) state = state.copyWith(allFilesGranted: granted);
    if (granted) await scanStorageAll();
  }

  Future<void> refreshCatalogAndStorage() async {
    final granted = await _scanner.hasAllFilesAccess();
    if (mounted) state = state.copyWith(allFilesGranted: granted);
    await CatalogLocalModelRepository.syncRemoteCatalog();
    await _load();
    granted ? await scanStorageAll() : await maybeAutoScan();
  }

  /// Conserva errores de PC como fallos y reserva el mensaje de permiso para Android.
  Future<void> _runScan(Future<List<DetectedModel>> Function() scanner) async {
    if (state.scanning) return;
    state = state.copyWith(scanning: true, scanError: null);
    try {
      final detected = await scanner();
      if (mounted) state = _applyScan(detected);
    } catch (e) {
      if (!mounted) return;
      _scanner.resetThrottles();
      final message = e is StateError ? e.message.toString() : '';
      final permissionMissing =
          message.contains('storage tree no concedido') ||
          message.contains('acceso a todos los archivos no concedido');
      state = state.copyWith(
        scanning: false,
        scanError: permissionMissing
            ? 'Permiso requerido.'
            : 'Escaneo falló: $e',
      );
    }
  }

  ModelsState _applyScan(
    List<DetectedModel> detected, {
    List<LocalModel>? models,
  }) {
    _lastDetected = detected;
    final r = _reconciler.reconcile(
      detected,
      currentModels: models ?? state.models,
    );
    return state.copyWith(
      scanning: false,
      models: r.models,
      detected: _hfCoordinator.mergeDetected(r.detected, _huggingFaceImports),
      scanError: null,
    );
  }
}
