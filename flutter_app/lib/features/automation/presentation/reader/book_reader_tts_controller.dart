import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/services/nano_runtime_api.dart';
import 'book_reader_markdown_formatter.dart';

/// Controlador de lectura en voz alta párrafo por párrafo sincronizada con el libro.
///
/// **QUÉ HACE:**
/// Divide el texto de la página o capítulo actual en párrafos legibles y los reproduce
/// secuencialmente con el motor TTS de Nano (`speakAndWait`), notificando el índice
/// activo para resaltar visualmente el párrafo en pantalla.
///
/// **CÓMO FUNCIONA:**
/// Usa un token entero `_sessionToken` para cancelar determinísticamente al cambiar de
/// página, pausar o cerrar la pantalla sin superponer audios ni filtrar `dispose()`.
///
/// **POR QUÉ EXISTE:**
/// Aporta experiencia "Escuchar libro" (Moon+ / Readest) sin hilos huérfanos (< 100 líneas).
final class BookReaderTtsController extends ChangeNotifier {
  bool _speaking = false;
  int _activeParagraph = -1;
  int _sessionToken = 0;

  bool get isSpeaking => _speaking;
  int get activeParagraph => _activeParagraph;

  /// Inicia lectura desde [startParagraph] y llama [onPageCompleted] al terminar la página.
  Future<void> startReading({
    required List<String> paragraphs,
    int startParagraph = 0,
    Future<bool> Function()? onPageCompleted,
  }) async {
    await stop();
    final playable = paragraphs.where((p) => p.trim().isNotEmpty).toList();
    if (playable.isEmpty) return;

    final token = ++_sessionToken;
    _speaking = true;
    notifyListeners();

    for (var i = startParagraph.clamp(0, playable.length - 1); i < playable.length; i++) {
      if (token != _sessionToken || !_speaking) return;
      final text = BookReaderMarkdownFormatter.toSpeechText(playable[i]);
      if (text.isEmpty) continue;
      _activeParagraph = i;
      notifyListeners();
      await NanoRuntimeApi.instance.speakAndWait(text);
    }

    if (token != _sessionToken || !_speaking) return;
    _speaking = false;
    _activeParagraph = -1;
    notifyListeners();
    if (onPageCompleted != null) {
      await onPageCompleted();
    }
  }

  /// Detiene inmediatamente cualquier locución en curso y libera el índice resaltado.
  Future<void> stop() async {
    _sessionToken++;
    if (!_speaking && _activeParagraph == -1) return;
    _speaking = false;
    _activeParagraph = -1;
    notifyListeners();
    await NanoRuntimeApi.instance.stopVoicePlayback();
  }

  @override
  void dispose() {
    _sessionToken++;
    _speaking = false;
    unawaited(NanoRuntimeApi.instance.stopVoicePlayback());
    super.dispose();
  }
}
