import 'dart:io';

import 'catalog_models.dart';

/// Valida que la ruta exista con la forma que consume su motor declarado,
/// o que corresponda a un destino virtual activo (`agy://`, `api://`, `pc://`).
bool isRunnableModelPath(String? path) {
  if (path == null || path.trim().isEmpty) return false;
  final candidate = path.trim();
  if (candidate.startsWith('agy://') ||
      candidate.startsWith('api://') ||
      candidate.startsWith('pc://')) {
    return true;
  }
  final backend = NeuralCatalog.backendForPath(candidate);
  // iOS solo posee runtime llama.cpp (GGUF); rutas LiteRT/MNN/Cactus heredadas no arrancan.
  if (Platform.isIOS && backend != ModelBackendType.gguf) return false;
  if (backend != ModelBackendType.mnn) {
    return File(candidate).existsSync();
  }

  // MNN usa un paquete; la carpeta debe contener la configuración que abre JNI.
  if (File(candidate).existsSync()) return true;
  return Directory(candidate).existsSync() &&
      File('$candidate${Platform.pathSeparator}llm_config.json').existsSync();
}
