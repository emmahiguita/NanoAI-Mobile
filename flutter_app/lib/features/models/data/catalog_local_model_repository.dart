import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:nanoai/core/models/catalog_models.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/features/models/domain/local_model.dart';
import 'package:nanoai/features/models/domain/local_model_repository.dart';
import 'package:nanoai/features/models/data/model_integrity.dart';
import 'mnn_omni_package.dart';
import 'remote_catalog_sync_service.dart';

part 'catalog_model_descriptions.part.dart';

/// Repositorio honesto: el estado de descarga se decide contra el filesystem
/// real de la app (files/nano/models/), nunca contra una constante.
class CatalogLocalModelRepository implements LocalModelRepository {
  const CatalogLocalModelRepository();

  /// Directorio de archivos locales de modelos. Resuelto vía getFilesDir del
  /// runtime; null si el canal no está disponible (sin runtime → nada
  /// aparece instalado, honesto).
  static Future<String?> modelsDir() async {
    try {
      final base = await NanoRuntimeApi.instance.getFilesDir();
      if (base == null || base.isEmpty) return null;
      final sep = Platform.pathSeparator;
      // En escritorio getFilesDir ya apunta a %LOCALAPPDATA%\NanoAI; evita anidar /nano/models.
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final dir = Directory('$base${sep}models');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        return dir.path;
      }
      final cleanBase = base.endsWith('/nano') || base.endsWith(r'\nano')
          ? base
          : (base.endsWith('/') || base.endsWith(r'\')
                ? '${base}nano'
                : '$base/nano');
      return '$cleanBase/models';
    } catch (error) {
      debugPrint('[models] No se pudo resolver modelsDir: $error');
      return null;
    }
  }

  /// Tope conservador de RAM en iPhone para evitar cierres por Jetsam al cargar KV + pesos.
  static const double _maxIosRamGb = 2.5;

  /// Determina si una entrada del catálogo puede ejecutarse en la plataforma actual.
  /// En iOS solo corren GGUF LLM de texto seguros para memoria Apple (llama.cpp Metal).
  static bool isRunnableOnPlatform(LmCatalogEntry entry) =>
      !Platform.isIOS ||
      (entry.kind == ModelKind.llm &&
          entry.backendType == ModelBackendType.gguf &&
          entry.tier != ModelTier.extreme &&
          entry.ramGb <= _maxIosRamGb &&
          entry.mmprojFile == null);

  /// Catálogo visible por plataforma. En iOS no ofrece motores exclusivos de
  /// Android que el usuario descargaría para descubrir que no puede cargarlos.
  static Iterable<LmCatalogEntry> get _visibleCatalog => Platform.isIOS
      ? NeuralCatalog.models.where(isRunnableOnPlatform)
      : NeuralCatalog.models;

  /// Nombres de modelos conversacionales ejecutables en el dispositivo actual.
  static List<String> get runnableChatModelNames => [
    for (final m in NeuralCatalog.chatModels)
      if (isRunnableOnPlatform(m)) m.name,
  ];

  // QUÉ HACE: Devuelve la lista inicial síncrona de modelos del catálogo.
  // CÓMO FUNCIONA: Mapea el catálogo visible a LocalModel sin esperar I/O de disco.
  // POR QUÉ: Garantiza que la pantalla nunca arranque vacía ni parpadee.
  static List<LocalModel> initialCatalog() {
    return _visibleCatalog
        .map((e) => _entryToModel(e, null, false))
        .toList();
  }

  /// Sincroniza el catálogo remoto JSON si el usuario/plataforma configuró una URL.
  static Future<void> syncRemoteCatalog() async {
    await RemoteCatalogSyncService.syncIfConfigured();
  }

  @override
  Future<List<LocalModel>> listModels() async {
    try {
      final dirPath = await modelsDir();
      final remote = await RemoteCatalogSyncService.loadCachedEntries();
      final seenFiles = <String>{};
      final merged = <LmCatalogEntry>[
        for (final entry in [..._visibleCatalog, ...remote])
          if (isRunnableOnPlatform(entry) && seenFiles.add(entry.file.toLowerCase()))
            entry,
      ];
      final models = <LocalModel>[];
      for (final entry in merged) {
        models.add(await _toModel(entry, dirPath));
      }
      return models;
    } catch (error, trace) {
      // Conserva el catálogo visible, pero registra la causa real para mantenimiento.
      debugPrint('[models] Falló la verificación del catálogo: $error\n$trace');
      return initialCatalog();
    }
  }

  Future<LocalModel> _toModel(LmCatalogEntry entry, String? dirPath) async {
    final path = dirPath == null
        ? null
        : '$dirPath${Platform.pathSeparator}${entry.file}';
    final installed = path != null && (entry.backendType == ModelBackendType.mnn
        ? await MnnOmniPackage.isInstalled(Directory(path))
        : await ModelIntegrity.verify(File(path), entry.sha256));
    return _entryToModel(entry, path, installed);
  }

  static LocalModel _entryToModel(
    LmCatalogEntry entry,
    String? destPath,
    bool installed,
  ) {
    return LocalModel(
      id: entry.file,
      name: entry.name,
      params: entry.params,
      quant: entry.quant,
      sizeGb: entry.sizeGb,
      ramGb: entry.ramGb,
      fileName: entry.file,
      description: _catalogDescriptionFor(entry.name),
      template: entry.template,
      tier: entry.tier,
      kind: entry.kind,
      downloadState: installed
          ? ModelDownloadState.installed
          : ModelDownloadState.notInstalled,
      progress: installed ? 1.0 : 0.0,
      url: entry.url,
      sha256: entry.sha256,
      backendType: entry.backendType,
      packageRevision: entry.packageRevision,
      localPath: installed ? destPath : null,
      active: false,
      loading: false,
      mmprojFile: entry.mmprojFile,
      mmprojUrl: entry.mmprojUrl,
      mmprojSha256: entry.mmprojSha256,
    );
  }

}
