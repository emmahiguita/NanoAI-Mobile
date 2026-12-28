part of 'nano_ai_controller.dart';

/// Admisión atómica: ninguna petición puede recibir respuestas de otro turno.
extension NanoAiControllerSubmission on NanoAiController {
  /// Un modo solicitado se aplica solo después de aceptar la tarea; cancelar
  /// invalida su resultado, pero no permite solapar trabajo todavía pendiente.
  Future<NanoTurnReceipt> submit(
    String input, {
    Iterable<String>? selectedIds,
    NanoMode? requestedMode,
    ({Object owner, String history})? voice,
  }) async {
    final prompt = input.trim();
    if (_disposed || prompt.isEmpty) {
      return NanoTurnReceipt(
        _requestId,
        NanoTurnOutcome.failed,
        'Escribe una instrucción.',
        accepted: false,
      );
    }
    if (isBusy || activity == NanoActivity.acting) {
      return NanoTurnReceipt(
        _requestId,
        NanoTurnOutcome.busy,
        'Hay una petición en curso. Espera su resultado.',
        accepted: false,
      );
    }
    _turnActive = true;
    _voiceTurnOwner = voice?.owner;
    final token = ++_requestId;
    // Enlace directo o petición explícita de descarga con URL entra al detector multimedia;
    // una pregunta normal con URL («resume https://...») permanece en el chat.
    final isBareUrl = RegExp(r'^https?://\S+$', caseSensitive: false)
        .hasMatch(prompt);
    final isExplicitDownload = RegExp(
      r'\b(descarg\w*|baja\w*|download|extrae\w*|guarda\w*)\b.*https?://|https?://.*\b(descarg\w*|baja\w*|mp3|mp4)\b',
      caseSensitive: false,
    ).hasMatch(prompt);
    final resolvedMode = requestedMode ??
        (voice != null
            ? NanoMode.quick
            : (mode == NanoMode.quick && (isBareUrl || isExplicitDownload)
                  ? NanoMode.media
                  : mode));
    // Permite que comandos de voz explícitos (ej. @dom) soliciten NanoMode.action sin romper quick por defecto.
    final turnMode = switch (resolvedMode) {
      NanoMode.action => NanoMode.action,
      NanoMode.media => NanoMode.media,
      _ => NanoMode.quick,
    };
    mode = turnMode;
    _mediaDownloader.cancelActive();
    answers = const [];
    suggestions = const [];
    detectedMedia = const [];
    activity = turnMode == NanoMode.action
        ? NanoActivity.acting
        : NanoActivity.thinking;
    status = turnMode == NanoMode.media
        ? 'Buscando archivos multimedia…'
        : 'Procesando…';
    _emit();
    try {
      if (turnMode == NanoMode.media) {
        final items = await _mediaDetector.detect(prompt);
        if (!_current(token)) return _cancelled(token);
        detectedMedia = items;
        activity = items.isEmpty ? NanoActivity.error : NanoActivity.success;
        status = items.isEmpty
            ? 'No se encontró un archivo descargable. Prueba con el enlace directo al video.'
            : '${items.length} recursos detectados; la descarga se confirma al guardar.';
        return NanoTurnReceipt(
          token,
          items.isEmpty ? NanoTurnOutcome.failed : NanoTurnOutcome.answered,
          status,
        );
      }
      if (turnMode == NanoMode.action) {
        final text = await actions.executeAuthorizedGoal(prompt);
        if (!_current(token)) return _cancelled(token);
        final receipt = NanoTurnReceipt.fromExecution(token, text);
        status = receipt.text;
        activity = receipt.outcome == NanoTurnOutcome.failed
            ? NanoActivity.error
            : NanoActivity.idle;
        return receipt;
      }
      final answer = await _query(
        prompt,
        token,
        selectedIds,
        voiceHistory: voice?.history,
      );
      if (!_current(token)) return _cancelled(token);
      answers = [answer];
      if (!answer.ok) throw StateError(answer.error ?? 'Respuesta vacía.');
      activity = NanoActivity.success;
      status = 'Listo.';
      suggestions = ChatSuggestionEngine.derive(answer.text, userPrompt: prompt);
      return NanoTurnReceipt(token, NanoTurnOutcome.answered, answer.text);
    } catch (error) {
      if (!_current(token)) return _cancelled(token);
      activity = NanoActivity.error;
      status = switch (error) {
        NanoUserActionRequiredException action => action.message,
        StateError stateError => stateError.message.toString(),
        TimeoutException _ =>
          'La consulta dejó de avanzar. Se solicitó detenerla.',
        _ => 'No se pudo completar la petición. Revisa la conexión.',
      };
      return NanoTurnReceipt(token, NanoTurnOutcome.failed, status);
    } finally {
      _activeProvider = null;
      _voiceTurnOwner = null;
      _turnActive = false;
      _emit();
    }
  }

  /// Invalida únicamente la consulta de este modo de voz, sin tocar acciones externas.
  void cancelVoiceQuery(Object owner) {
    if (!_turnActive || !identical(owner, _voiceTurnOwner)) return;
    _cancelQuery();
    ++_requestId;
    activity = NanoActivity.idle;
    status = 'Conversación por voz detenida.';
    _emit();
  }

  /// Un resultado cancelado no puede transformarse en la respuesta de otra tarea.
  NanoTurnReceipt _cancelled(int id) => NanoTurnReceipt(
    id,
    NanoTurnOutcome.cancelled,
    'Petición detenida; revisa cualquier acción iniciada.',
  );
}
