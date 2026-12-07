// windows_engine_model_resolver.dart — Resuelve modelos locales PC a un GGUF ejecutable (< 120 líneas).
//
// QUÉ HACE:
// Traduce la ruta seleccionada por el usuario en escritorio (archivo `.gguf` directo o
// manifiesto local de Ollama en `.../ollama/manifests/...`) a la ruta física de un binario
// GGUF válido (verificando cabecera mágica `GGUF` de 4 bytes) para `nanortime.exe`.
//
// CÓMO FUNCIONA:
// 1. Si el archivo ya comienza por los bytes `GGUF`, lo devuelve directamente.
// 2. Si es un manifiesto JSON de Ollama (< 128 KB con `layers`), localiza la capa
//    `application/vnd.ollama.image.model`, sube hasta el directorio padre `ollama` y
//    resuelve `<root>/blobs/sha256-<digest>`.
// 3. Si el archivo no es GGUF (p. ej. `.litertlm` o `.mnn`), devuelve un error claro
//    en lugar de lanzar `nanortime.exe` contra un formato incompatible.
//
// POR QUÉ EXISTE:
// Permite que todos los modelos Ollama y GGUF detectados en el PC carguen y respondan
// de forma real en el chat de NanoAI Escritorio sin servidores externos obligatorios.
library;

import 'dart:convert';
import 'dart:io';

/// Resultado de resolver una ruta de modelo para `nanortime.exe` / `llama-server.exe`.
class DesktopModelResolution {
  const DesktopModelResolution({this.ggufPath, this.error});

  final String? ggufPath;
  final String? error;

  bool get isValid => ggufPath != null && error == null;
}

abstract final class WindowsEngineModelResolver {
  /// Localiza el binario nativo del motor (`nanortime.exe` / `llama-server.exe`).
  static String? findEngineBinary() {
    final exeDir = File(Platform.resolvedExecutable).parent;
    final localApp = Platform.environment['LOCALAPPDATA'] ?? '';
    final sep = Platform.pathSeparator;
    final candidates = <String>[
      '${exeDir.path}${sep}nanortime.exe',
      '${exeDir.path}${sep}llama-server.exe',
      if (localApp.isNotEmpty) '$localApp\\Programs\\NanoAI\\nanortime.exe',
      if (localApp.isNotEmpty) '$localApp\\Programs\\NanoAI\\llama-server.exe',
    ];
    for (final base in [Directory.current, exeDir]) {
      var cur = base;
      for (var depth = 0; depth < 5; depth++) {
        candidates.add('${cur.path}${sep}target${sep}release${sep}nanortime.exe');
        candidates.add('${cur.path}${sep}target${sep}debug${sep}nanortime.exe');
        final parent = cur.parent;
        if (parent.path == cur.path) break;
        cur = parent;
      }
    }
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  /// Resuelve [rawPath] a un archivo GGUF real o devuelve un diagnóstico claro.
  static DesktopModelResolution resolve(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) {
      return const DesktopModelResolution();
    }
    final path = rawPath.trim();
    final file = File(path);
    if (!file.existsSync()) {
      return DesktopModelResolution(
        error: 'El archivo del modelo no existe en disco: $path',
      );
    }

    // 1. Archivo GGUF directo (extensión .gguf o blob con cabecera mágica GGUF).
    if (_hasGgufMagic(file)) {
      return DesktopModelResolution(ggufPath: file.path);
    }

    // 2. Manifiesto JSON de Ollama -> resolver blob sha256-<digest>.
    final ollamaBlob = _resolveOllamaManifest(file);
    if (ollamaBlob != null) {
      if (_hasGgufMagic(ollamaBlob)) {
        return DesktopModelResolution(ggufPath: ollamaBlob.path);
      }
      return DesktopModelResolution(
        error: 'El blob de Ollama no tiene cabecera GGUF válida: ${ollamaBlob.path}',
      );
    }

    // 3. Formatos no soportados por nanortime.exe en PC (LiteRT / MNN / ONNX).
    final lower = path.toLowerCase();
    if (lower.endsWith('.litertlm') || lower.endsWith('.task') || lower.endsWith('.mnn')) {
      return const DesktopModelResolution(
        error:
            'Este archivo es un modelo móvil (LiteRT/MNN). En PC selecciona un modelo GGUF u Ollama.',
      );
    }
    return DesktopModelResolution(
      error: 'Formato de modelo no compatible con el motor local GGUF: ${file.path}',
    );
  }

  /// Verifica los 4 bytes iniciales `GGUF` (0x47 0x47 0x55 0x46) sin cargar el archivo.
  static bool _hasGgufMagic(File file) {
    RandomAccessFile? raf;
    try {
      raf = file.openSync(mode: FileMode.read);
      final header = raf.readSync(4);
      return header.length == 4 &&
          header[0] == 0x47 &&
          header[1] == 0x47 &&
          header[2] == 0x55 &&
          header[3] == 0x46;
    } catch (_) {
      return false;
    } finally {
      try {
        raf?.closeSync();
      } catch (_) {}
    }
  }

  /// Si [file] es un manifiesto JSON de Ollama, devuelve el [File] del blob del modelo.
  static File? _resolveOllamaManifest(File file) {
    try {
      final len = file.lengthSync();
      if (len <= 0 || len > 131072) return null;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) return null;
      final layers = decoded['layers'];
      if (layers is! List) return null;
      String? digest;
      for (final layer in layers) {
        if (layer is Map) {
          final media = layer['mediaType']?.toString() ?? '';
          if (media.contains('ollama.image.model')) {
            digest = layer['digest']?.toString();
            break;
          }
        }
      }
      if (digest == null || !digest.startsWith('sha256:')) return null;
      final blobName = digest.replaceFirst(':', '-');
      var cur = file.parent;
      for (var depth = 0; depth < 8; depth++) {
        final candidate = File('${cur.path}${Platform.pathSeparator}blobs${Platform.pathSeparator}$blobName');
        if (candidate.existsSync()) return candidate;
        final parent = cur.parent;
        if (parent.path == cur.path) break;
        cur = parent;
      }
    } catch (_) {}
    return null;
  }
}
