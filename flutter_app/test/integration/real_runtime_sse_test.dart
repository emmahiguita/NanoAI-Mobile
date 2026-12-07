import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/services/engine_status.dart' as runtime_status;
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import 'package:nanoai/core/services/windows_engine_port_allocator.dart';
import 'package:nanoai/features/models/data/desktop_model_storage_scanner.dart';

/// Prueba selección Rust, supervisor GGUF, puerto real y tokens SSE del Chat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = Platform.environment['NANOAI_REAL_MODEL_MANIFEST'];

  test(
    'Chat carga Qwen Ollama en NanoRuntime y recibe tokens SSE reales',
    () async {
      final found = await DesktopModelStorageScanner.scanDesktopModels();
      final model = found.firstWhere(
        (item) => item.name.toLowerCase().contains('qwen2.5:3b') && item.usable,
      );
      expect(model.source, 'Ollama');
      expect(model.path, isNotNull);
      final expectedPort = await WindowsEnginePortAllocator.select(
        preferred: 8080,
      );
      const mnnChannel = MethodChannel('com.nanoai/mnn');
      final messenger = TestDefaultBinaryMessengerBinding
          .instance
          .defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(mnnChannel, (_) async => true);

      // Reemplaza el HTTP falso de flutter_test solo dentro de esta prueba real.
      await HttpOverrides.runZoned(
        () async {
          final engine = RuntimeEngineNotifier(NanoRuntimeApi.instance);
          try {
            final ready = await engine.start(modelPath: model.path);
            expect(
              ready.phase,
              runtime_status.EnginePhase.ready,
              reason: ready.reason,
            );
            expect(ready.port, expectedPort);
            final request = engine.client.generateStream(
              prompt: 'Responde con una frase breve en español sobre modelos locales.',
              temperature: 0.2,
              topP: 0.9,
              maxTokens: 48,
              sessionId: 'real-runtime-flutter-client',
            );
            final tokens = await request.stream
                .timeout(const Duration(minutes: 2))
                .toList();
            final answer = tokens.map((token) => token.content).join().trim();
            expect(answer, isNotEmpty);
            expect(tokens.any((token) => token.stop), isTrue);
            // Conserva respuesta y puerto efectivos para distinguir inferencia real.
            // ignore: avoid_print
            print('Puerto ${ready.port}; respuesta real del chat: $answer');
          } finally {
            await NanoRuntimeApi.instance.engineStop();
            engine.dispose();
            messenger.setMockMethodCallHandler(mnnChannel, null);
          }
        },
        createHttpClient: _RealHttpOverrides().createHttpClient,
      );
    },
    skip: manifest == null || manifest.isEmpty,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// Evita el cliente 400 de `flutter_test` para esta prueba de red explícita.
class _RealHttpOverrides extends HttpOverrides {
  // `super` crea el HttpClient de dart:io y omite el fake 400 del binding.
  @override
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context);
}
