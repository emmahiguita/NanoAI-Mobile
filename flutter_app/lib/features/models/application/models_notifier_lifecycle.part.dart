// models_notifier_lifecycle.part.dart — Activación, liberación y borrado de modelos en ModelsNotifier.
// QUÉ HACE: Centraliza los métodos de ciclo de vida y selección de archivos locales/SD.
// CÓMO FUNCIONA: Mixin sobre StateNotifier<ModelsState> para exponer métodos de instancia sin warnings.
// POR QUÉ: Mantiene models_notifier.dart bajo el límite estricto de 199 líneas.
part of 'models_notifier.dart';

mixin _ModelsNotifierLifecycle on StateNotifier<ModelsState> {
  Ref get _ref;
  ModelsLifecycleDelegate get _lifecycle;
  CustomModelPickerService get _picker;
  ModelsScanCoordinator get _scanner;
  ModelsHuggingFaceImportCoordinator get _hfCoordinator;
  String? get _downloadingId;
  List<DetectedModel> get _huggingFaceImports;
  set _huggingFaceImports(List<DetectedModel> value);
  void _update(
    String id, {
    ModelDownloadState? downloadState,
    double? progress,
    bool clearError = false,
  });

  Future<void> loadModel(String id, {bool confirmedExtreme = false}) async {
    final item = state.models.where((m) => m.id == id).firstOrNull;
    if (item != null &&
        await _lifecycle.loadModel(
          ref: _ref,
          item: item,
          confirmedExtreme: confirmedExtreme,
        ) &&
        mounted) {
      state = state.copyWith(models: List.from(state.models));
    }
  }

  Future<void> unloadModel() async {
    await _lifecycle.unloadModel(_ref);
    if (mounted) state = state.copyWith(models: List.from(state.models));
  }

  Future<void> unloadVoiceModel() async {
    await _lifecycle.unloadVoiceModel();
    if (mounted) state = state.copyWith(models: List.from(state.models));
  }

  Future<bool> deleteModel(String id) async {
    final item = state.models.where((m) => m.id == id).firstOrNull;
    if (item == null || _downloadingId == id) return false;
    final deleted = await _lifecycle.deleteModel(ref: _ref, item: item);
    if (deleted && mounted) {
      _update(
        id,
        downloadState: ModelDownloadState.notInstalled,
        progress: 0,
        clearError: true,
      );
    }
    return deleted;
  }

  Future<bool> deleteDetectedModel(
    DetectedModel model, {
    bool deletePhysicalFile = true,
  }) async {
    final deleted = await _lifecycle.deleteDetectedModel(
      ref: _ref,
      model: model,
      deletePhysicalFile: deletePhysicalFile,
    );
    if (deleted) {
      _huggingFaceImports = _huggingFaceImports
          .where((m) => m.path != model.path && m.uri != model.uri)
          .toList(growable: false);
      final prefs = await SharedPreferences.getInstance();
      await _hfCoordinator.saveImports(prefs, _huggingFaceImports);
      if (!mounted) return deleted;
      state = state.copyWith(
        detected: state.detected
            .where((m) => m.path != model.path && m != model)
            .toList(),
      );
    }
    return deleted;
  }

  Future<void> useDetected(DetectedModel model) async {
    if (!model.usable) {
      state = state.copyWith(
        scanError: 'Archivo incompatible: se requiere cabecera GGUF válida.',
      );
      return;
    }
    if (state.loadingDetectedUri != null) return;
    if (model.path == null) {
      state = state.copyWith(loadingDetectedUri: model.uri);
    }
    try {
      await _lifecycle.useDetected(
        ref: _ref,
        model: model,
        openFd: _scanner.openFd,
      );
    } catch (e) {
      if (mounted) {
        state = state.copyWith(scanError: 'No se pudo abrir ${model.name}: $e');
      }
    } finally {
      if (mounted && model.path == null) {
        state = state.copyWith(loadingDetectedUri: null);
      }
    }
  }

  Future<bool> pickCustomModelFile() async {
    try {
      final model = await _picker.pickModel();
      if (model == null || !mounted) return false;
      state = state.copyWith(
        detected: [
          model,
          for (final m in state.detected)
            if (m.path != model.path) m,
        ],
        scanError: null,
      );
      await useDetected(model);
      return true;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          scanError: e.toString().replaceFirst(
            RegExp(r'^(FormatException|FileSystemException):\s*'),
            '',
          ),
        );
      }
      return false;
    }
  }
}
