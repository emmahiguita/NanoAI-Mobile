import 'dart:async';

import 'package:llama_cpp_dart/llama_cpp_dart.dart';

import 'ios_gguf_prompt_budget.dart';
import 'ios_gguf_request.dart';
import 'llm_engine_client.dart';

/// Ejecuta un turno de chat GGUF en llama.cpp con presupuesto de contexto y
/// cierre seguro del stream.
///
/// Se separa del adaptador para respetar el límite de líneas y para que el
/// adaptador conserve solo el ciclo de vida del motor.
final class IosGgufTurnRunner {
  IosGgufTurnRunner({
    required this.engine,
    required this.request,
    required this.onFinished,
  });

  final LlamaEngine engine;
  final IosGgufRequest request;
  final Future<void> Function() onFinished;

  bool get _closed => request.output.isClosed;

  /// Crea el chat, recorta el contexto y transmite tokens sin escribir jamás
  /// sobre un `StreamController` ya cerrado por `cancel()`.
  Future<void> run({
    required String prompt,
    required double temperature,
    required double topP,
    required int maxTokens,
    String? context,
    List<Map<String, String>>? history,
  }) async {
    try {
      final chat = await engine.createChat();
      if (_closed) {
        await chat.dispose();
        return;
      }
      request.chat = chat;
      final plan = IosGgufPromptBudget.plan(
        prompt: prompt,
        context: context,
        history: history,
        maxTokens: maxTokens,
      );
      _addMessages(chat, plan);
      request.subscription = chat
          .generate(
            sampler: SamplerParams(temperature: temperature, topP: topP),
            maxTokens: maxTokens,
          )
          .listen(
            (event) {
              if (event is TokenEvent) {
                _emit(LLMStreamToken(content: event.text, stop: false));
              } else if (event is DoneEvent) {
                if (event.trailingText.isNotEmpty) {
                  _emit(LLMStreamToken(content: event.trailingText, stop: false));
                }
                _emit(const LLMStreamToken(content: '', stop: true));
              }
            },
            onError: (Object error, StackTrace trace) =>
                _emitError(_friendly(error), trace),
            onDone: () => unawaited(onFinished()),
          );
    } catch (error, trace) {
      _emitError(_friendly(error), trace);
      await onFinished();
    }
  }

  /// Añade system, historial recortado y prompt en el orden del chat template.
  void _addMessages(EngineChat chat, IosGgufPromptPlan plan) {
    final system = plan.system;
    if (system != null) chat.addSystem(system);
    for (final item in plan.history) {
      final role = item['role']?.toLowerCase();
      final content = item['content'] ?? '';
      if (content.isEmpty) continue;
      if (role == 'system') {
        chat.addSystem(content);
      } else if (role == 'assistant') {
        chat.addAssistant(content);
      } else {
        chat.addUser(content);
      }
    }
    chat.addUser(plan.prompt);
  }

  void _emit(LLMStreamToken token) {
    if (!_closed) request.output.add(token);
  }

  void _emitError(Object error, StackTrace trace) {
    if (!_closed) request.output.addError(error, trace);
  }

  /// Traduce el fallo nativo de contexto lleno a un mensaje accionable.
  Object _friendly(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('prefill') || text.contains('context full')) {
      return StateError(
        'El contexto del modelo se llenó. Reintenta con un mensaje más corto '
        'o elimina parte del historial.',
      );
    }
    return error;
  }
}
