import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/windows_engine_model_resolver.dart';
import 'package:nanoai/features/models/data/desktop_model_storage_scanner.dart';

/// Comprueba con FFI real que Rust descubre y Flutter resuelve el modelo Ollama instalado.
void main() {
  final manifest = Platform.environment['NANOAI_REAL_MODEL_MANIFEST'];

  test(
    'Rust encuentra Qwen Ollama y Flutter resuelve su blob GGUF real',
    () async {
      final found = await DesktopModelStorageScanner.scanDesktopModels();
      final model = found.firstWhere(
        (item) => item.name.toLowerCase().contains('qwen2.5:3b') && item.usable,
      );
      expect(model.source, 'Ollama');
      expect(model.path, isNotNull);
      if (manifest != null) expect(model.path!.toLowerCase(), contains('qwen2.5'));

      final resolved = WindowsEngineModelResolver.resolve(model.path);
      expect(resolved.isValid, isTrue, reason: resolved.error);
      expect(await File(resolved.ggufPath!).length(), greaterThan(1000000000));
    },
    skip: manifest == null || manifest.isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
