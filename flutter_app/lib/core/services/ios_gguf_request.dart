import 'dart:async';

import 'package:llama_cpp_dart/llama_cpp_dart.dart';

import 'llm_engine_client.dart';

/// Conserva recursos nativos de un turno hasta cierre o cancelación.
final class IosGgufRequest {
  final StreamController<LLMStreamToken> output;
  EngineChat? chat;
  StreamSubscription<GenerationEvent>? subscription;

  IosGgufRequest(this.output);

  /// Desasocia el chat antes de liberarlo para evitar dobles disposiciones.
  Future<void> releaseChat() async {
    final current = chat;
    chat = null;
    if (current != null) await current.dispose();
  }
}
