import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import 'package:nanoai/core/services/desktop_ollama_runtime.dart';
import 'package:nanoai/features/models/data/desktop_model_storage_scanner.dart';

/// Verifica la ruta real de modelo Ollama hasta la respuesta streaming del chat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = Platform.environment['NANOAI_REAL_MODEL_MANIFEST'];
  final runAll = Platform.environment['NANOAI_REAL_OLLAMA_ALL'] == '1';

  test(
    'Chat de escritorio carga modelo Ollama y recibe tokens reales',
    () async {
      final models = await DesktopModelStorageScanner.scanDesktopModels();
      final selected = runAll
          ? models
                .where(
                  (item) =>
                      item.usable &&
                      DesktopOllamaRuntime.modelNameForPath(item.path) != null,
                )
                .map((item) => item.path!)
                .toSet()
                .toList()
          : <String>[manifest!];
      if (runAll && manifest != null && !selected.contains(manifest)) {
        selected.add(manifest);
      }
      expect(
        selected,
        isNotEmpty,
        reason: 'No se encontró el manifiesto seleccionado.',
      );
      await HttpOverrides.runZoned(() async {
        final engine = RuntimeEngineNotifier(NanoRuntimeApi.instance);
        const mnnChannel = MethodChannel('com.nanoai/mnn');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(mnnChannel, (_) async => true);
        try {
          for (final modelPath in selected) {
            final modelName = DesktopOllamaRuntime.modelNameForPath(modelPath)!;
            // ignore: avoid_print
            print('Probando por chat: $modelName');
            expect(
              await engine.ensureReady(modelPath: modelPath),
              isTrue,
              reason: '$modelName: ${engine.reason}',
            );
            expect(engine.currentModelPath, modelPath);
            final result = engine.client.generateStream(
              prompt:
                  'Responde brevemente en español: ¿qué es un modelo local?',
              temperature: 0.2,
              maxTokens: 128,
              sessionId: 'desktop-ollama-chat-integration',
            );
            final tokens = await result.stream
                .timeout(const Duration(minutes: 5))
                .toList();
            final answer = tokens.map((token) => token.content).join().trim();
            expect(answer, isNotEmpty, reason: '$modelName no produjo texto.');
            expect(tokens.any((token) => token.stop), isTrue);
            // ignore: avoid_print
            print('Chat real OK: $modelName -> $answer');
            await _unloadModel(modelName);
          }
        } finally {
          engine.dispose();
          messenger.setMockMethodCallHandler(mnnChannel, null);
        }
      }, createHttpClient: _RealHttpOverrides().createHttpClient);
    },
    skip: !runAll && (manifest == null || manifest.isEmpty),
    timeout: const Timeout(Duration(minutes: 25)),
  );
}

/// Descarga solo el modelo de la prueba para no acumular pesos en memoria.
Future<void> _unloadModel(String model) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:11434/api/generate'),
    );
    request.headers.contentType = ContentType.json;
    request.write(
      '{"model":"$model","prompt":"","stream":false,"keep_alive":0}',
    );
    final response = await request.close().timeout(const Duration(seconds: 30));
    await response.drain<void>();
  } finally {
    client.close(force: true);
  }
}

/// Usa el cliente HTTP nativo en vez de la respuesta simulada de `flutter_test`.
class _RealHttpOverrides extends HttpOverrides {
  @override
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context);
}
