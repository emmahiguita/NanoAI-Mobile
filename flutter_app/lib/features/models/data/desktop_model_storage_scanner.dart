// desktop_model_storage_scanner.dart
//
// QUÉ HACE:
// Escanea universalmente todos los modelos IA locales en PC delegando el 100% del
// recorrido de disco, lectura de manifiestos Ollama y sonda TCP de servidores al
// runtime nativo Rust (`nano_desktop_runtime.dll`) mediante FFI en un Isolate.
//
// CÓMO FUNCIONA:
// - Invoca `DesktopRustBindings.dispatchModels('scanAll', {'dirs': extraDirs})`
//   para descubrir GGUF, LiteRT, MNN, SafeTensors, ONNX, GGML y Ollama sin bloquear UI.
// - Expone `probeLocalEndpointsRust()` para comprobar Ollama, LM Studio, llama.cpp,
//   vLLM y NanoRuntime en < 200 ms.
// - Una respuesta inválida o runtime ausente se reporta como error; lista vacía solo
//   significa que el escaneo Rust terminó correctamente y no encontró modelos.
//
// POR QUÉ EXISTE:
// Unifica el descubrimiento universal de modelos PC sobre Rust real (< 195 líneas).
library;

import 'dart:io';

import '../../../core/platform/desktop_rust_bindings.dart';
import '../domain/detected_model.dart';

/// Estado real de un servidor de inferencia local sondeado por Rust en localhost.
class DesktopLocalEndpointStatus {
  const DesktopLocalEndpointStatus({
    required this.id,
    required this.label,
    required this.url,
    required this.online,
  });

  final String id;
  final String label;
  final String url;
  final bool online;
}

abstract final class DesktopModelStorageScanner {
  /// Directorio principal de modelos locales gestionados por NanoAI en escritorio.
  static String defaultModelsDir() {
    final base =
        Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    final dir = Directory(
      '$base${Platform.pathSeparator}NanoAI${Platform.pathSeparator}models',
    );
    if (!dir.existsSync()) {
      try {
        dir.createSync(recursive: true);
      } catch (_) {}
    }
    return dir.path;
  }

  /// Ejecuta el escaneo universal de modelos en el dispositivo vía FFI Rust (`scanAll`).
  static Future<List<DetectedModel>> scanDesktopModels() async {
    final exeDir = File(Platform.resolvedExecutable).parent;
    final sep = Platform.pathSeparator;
    final extraDirs = <String>{
      defaultModelsDir(),
      '${exeDir.path}${sep}models',
      '${exeDir.path}${sep}data',
    };
    for (final base in [Directory.current, exeDir]) {
      var cur = base;
      for (var depth = 0; depth < 4; depth++) {
        final candidate = Directory('${cur.path}${sep}models');
        if (candidate.existsSync()) extraDirs.add(candidate.path);
        final parent = cur.parent;
        if (parent.path == cur.path) break;
        cur = parent;
      }
    }

    try {
      final res = await DesktopRustBindings.dispatchModels('scanAll', {
        'dirs': extraDirs.toList(growable: false),
      });
      if (res['ok'] != true) throw _nativeFailure(res);
      final data = res['result'] ?? res['data'];
      final rawModels = data is Map ? data['models'] : null;
      if (rawModels is! List) {
        throw StateError(
          'El runtime Rust devolvió una lista de modelos inválida.',
        );
      }
      return _parseRustModels(rawModels);
    } on StateError {
      rethrow;
    } catch (error) {
      throw StateError('No se pudo ejecutar el escáner Rust: $error');
    }
  }

  /// Sondea en paralelo (TCP < 150 ms) servidores IA locales reales desde Rust.
  static Future<List<DesktopLocalEndpointStatus>>
  probeLocalEndpointsRust() async {
    try {
      final res = await DesktopRustBindings.dispatchModels(
        'probeEndpoints',
        const <String, dynamic>{},
      );
      if (res['ok'] != true) throw _nativeFailure(res);
      final data = res['result'] ?? res['data'];
      final raw = data is Map ? data['endpoints'] : null;
      if (raw is! List) {
        throw StateError(
          'El runtime Rust devolvió una lista de servicios inválida.',
        );
      }
      return [
        for (final item in raw)
          if (item is Map)
            DesktopLocalEndpointStatus(
              id: '${item['id'] ?? ''}',
              label: '${item['label'] ?? item['id'] ?? ''}',
              url: '${item['url'] ?? ''}',
              online: item['online'] == true,
            ),
      ];
    } on StateError {
      rethrow;
    } catch (error) {
      throw StateError('No se pudo sondear los servicios locales: $error');
    }
  }

  /// Convierte el error real de FFI a un mensaje legible sin fingir resultados vacíos.
  static StateError _nativeFailure(Map<String, dynamic> response) {
    final detail = response['error'] ?? response['message'] ?? response['code'];
    return StateError(
      detail == null
          ? 'El runtime Rust rechazó la operación de modelos.'
          : 'El runtime Rust rechazó la operación de modelos: $detail',
    );
  }

  static List<DetectedModel> _parseRustModels(List<dynamic> rawModels) {
    final out = <DetectedModel>[];
    for (final item in rawModels) {
      if (item is! Map) continue;
      final path = '${item['path'] ?? ''}'.trim();
      final name = '${item['name'] ?? ''}'.trim();
      if (path.isEmpty || name.isEmpty) continue;
      final sizeBytes = (item['sizeBytes'] as num?)?.toInt() ?? 0;
      final format = _parseFormat('${item['format'] ?? ''}');
      final validGguf = item['validGguf'] == true;
      final source = '${item['source'] ?? 'Disco local'}';
      out.add(
        DetectedModel(
          name: name,
          sizeBytes: sizeBytes,
          uri: Uri.file(path).toString(),
          format: format,
          magicOk: format == DetectedModelFormat.gguf ? validGguf : true,
          path: path,
          source: source,
        ),
      );
    }
    return out;
  }

  static DetectedModelFormat _parseFormat(String raw) =>
      switch (raw.toLowerCase()) {
        'gguf' => DetectedModelFormat.gguf,
        'safetensors' => DetectedModelFormat.safetensors,
        'onnx' => DetectedModelFormat.onnx,
        'litert' => DetectedModelFormat.litert,
        'mnn' => DetectedModelFormat.mnn,
        'ggml' => DetectedModelFormat.ggml,
        'ollama' => DetectedModelFormat.ollama,
        _ => DetectedModelFormat.onnx,
      };
}
