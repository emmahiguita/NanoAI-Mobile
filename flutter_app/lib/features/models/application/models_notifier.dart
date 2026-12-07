// models_notifier.dart — Notificador de estado del catálogo neural móvil.
// QUÉ HACE: Administra catálogo, descargas, selección y eliminación de modelos locales y SD.
// CÓMO FUNCIONA: Orquesta servicios especializados delegando escaneo, descarga, HF y ciclo de vida.
// POR QUÉ: Centraliza la reactividad de la UI asegurando arquitectura limpia y código < 199 líneas.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'custom_model_picker_service.dart';
import 'models_download_service.dart';
import 'models_huggingface_import_coordinator.dart';
import 'models_lifecycle_delegate.dart';
import 'models_reconciliation_service.dart';
import 'models_scan_coordinator.dart';
import 'models_state.dart';
import '../data/hugging_face_gguf_import_service.dart';
import '../data/catalog_local_model_repository.dart';
import '../data/channel_model_storage_repository.dart';
import '../domain/detected_model.dart';
import '../domain/local_model.dart';
import '../domain/local_model_repository.dart';
import '../domain/model_storage_repository.dart';

part 'models_notifier_lifecycle.part.dart';
part 'models_notifier_scan.part.dart';

const _downloadDirPrefKey = 'nanoai_model_download_dir';

class ModelsNotifier extends StateNotifier<ModelsState>
    with _ModelsNotifierScan, _ModelsNotifierLifecycle {
  @override
  final Ref _ref;
  final LocalModelRepository _repository;
  final ModelsDownloadService _downloader;
  @override
  final ModelsScanCoordinator _scanner;
  final Future<String?> Function() _modelsDir;
  @override
  final _reconciler = const ModelsReconciliationService();
  @override
  final _lifecycle = const ModelsLifecycleDelegate();
  @override
  final _picker = const CustomModelPickerService();
  @override
  final _hfCoordinator = ModelsHuggingFaceImportCoordinator();
  @override
  String? _downloadingId;
  int _downloadGeneration = 0;
  @override
  List<DetectedModel>? _lastDetected;
  @override
  List<DetectedModel> _huggingFaceImports = const [];

  ModelsNotifier(
    this._ref,
    this._repository, {
    ModelsDownloadService? downloader,
    ModelStorageRepository? storage,
    Future<String?> Function()? modelsDir,
  }) : _downloader = downloader ?? ModelsDownloadService(),
       _scanner = ModelsScanCoordinator(
         storage: storage ?? const ChannelModelStorageRepository(),
       ),
       _modelsDir = modelsDir ?? CatalogLocalModelRepository.modelsDir,
       super(
         ModelsState(models: CatalogLocalModelRepository.initialCatalog()),
       ) {
    _load();
  }

  @override
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dir = prefs.getString(_downloadDirPrefKey);
      _huggingFaceImports = await _hfCoordinator.readSavedImports(prefs);
      final raw = await _repository.listModels();
      final models = await _reconciler.verifyConfiguredDirectory(raw, dir);
      if (!mounted) return;
      state = _lastDetected != null && !state.scanning
          ? _applyScan(
              _lastDetected!,
              models: models,
            ).copyWith(downloadDir: dir)
          : state.copyWith(
              models: models,
              detected: _hfCoordinator.mergeDetected(
                state.detected,
                _huggingFaceImports,
              ),
              downloadDir: dir,
            );
    } catch (e) {
      debugPrint('[models] listModels falló: $e');
    }
  }

  Future<void> setDownloadDir(String? path) async {
    state = state.copyWith(downloadDir: path);
    final prefs = await SharedPreferences.getInstance();
    path == null
        ? await prefs.remove(_downloadDirPrefKey)
        : await prefs.setString(_downloadDirPrefKey, path);
  }

  Future<void> downloadModel(String id) async {
    final item = state.models.where((m) => m.id == id).firstOrNull;
    if (item == null || item.installed || _downloadingId != null) return;
    _downloadingId = id;
    final gen = ++_downloadGeneration;
    await _downloader.startDownload(
      item: item,
      configuredDir: state.downloadDir,
      defaultDirGetter: _modelsDir,
      onUpdate: (st, p, {path, error}) {
        if (!mounted || gen != _downloadGeneration || _downloadingId != id) return;
        if (st == ModelDownloadState.installed || st == ModelDownloadState.failed) {
          _downloadingId = null;
        }
        _update(
          id,
          downloadState: st,
          progress: p,
          localPath: path,
          error: error,
          clearError: st == ModelDownloadState.installed,
        );
      },
    );
  }

  void cancelDownload() {
    _downloadGeneration++;
    _downloader.cancel();
    final currentId = _downloadingId;
    if (currentId == null) return;
    _downloadingId = null;
    _update(currentId, downloadState: ModelDownloadState.failed, progress: 0, error: 'descarga cancelada');
  }

  @override
  void _update(
    String id, {
    ModelDownloadState? downloadState,
    double? progress,
    String? localPath,
    String? error,
    bool clearError = false,
  }) {
    state = state.copyWith(
      models: [
        for (final m in state.models)
          m.id == id
              ? m.copyWith(
                  downloadState: downloadState,
                  progress: progress,
                  localPath: localPath,
                  error: error,
                  clearError: clearError,
                )
              : m,
      ],
    );
  }

  Future<List<HuggingFaceGgufArtifact>> inspectHuggingFaceLink(String url) =>
      _hfCoordinator.inspectLink(url);

  Future<DetectedModel> importHuggingFaceArtifact(
    HuggingFaceGgufArtifact artifact, {
    void Function(double progress)? onProgress,
  }) async {
    final imported = await _hfCoordinator.importArtifact(
      artifact: artifact,
      configuredDir: state.downloadDir,
      defaultDirGetter: _modelsDir,
      onProgress: onProgress,
    );
    _huggingFaceImports = _hfCoordinator.mergeDetected(_huggingFaceImports, [
      imported,
    ]);
    final prefs = await SharedPreferences.getInstance();
    await _hfCoordinator.saveImports(prefs, _huggingFaceImports);
    if (mounted) {
      state = state.copyWith(
        detected: _hfCoordinator.mergeDetected(state.detected, [imported]),
        scanError: null,
      );
    }
    return imported;
  }

  @override
  void dispose() {
    _downloader.dispose();
    super.dispose();
  }
}
