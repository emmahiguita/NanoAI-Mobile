part of 'conversation_detail_sheet.dart';

/// [ConversationDetailTypewriter] — Efecto de escritura progresiva y háptica para sugerencias IA (< 90 líneas).
// QUÉ HACE: Escribe progresivamente un texto en el compositor simulando generación en tiempo real.
// CÓMO FUNCIONA: Desglosa la cadena en caracteres con intervalos de 12-16ms y emite micro-haptics en espacios/puntos.
// POR QUÉ: Permite visualizar de forma profesional cómo Nano IA compone la respuesta sin bloquear el hilo principal.
extension ConversationDetailTypewriter on _ConversationDetailSheetState {
  /// Escribe el texto en [_inputController] con un efecto typewriter fluido y háptico.
  Future<void> _typewriterInjectText(String targetText) async {
    if (!mounted || targetText.isEmpty) return;

    // Si el usuario tiene desactivadas las animaciones, inyecta directo
    if (NanoMotion.reduceMotion(context)) {
      _inputController.text = targetText;
      _inputController.selection = TextSelection.collapsed(
        offset: targetText.length,
      );
      return;
    }

    _inputController.text = '';
    const stepDuration = Duration(milliseconds: 14);

    for (int i = 1; i <= targetText.length; i++) {
      if (!mounted) return;
      _inputController.text = targetText.substring(0, i);
      _inputController.selection = TextSelection.collapsed(offset: i);

      final char = targetText[i - 1];
      if (i % 7 == 0 || char == ' ' || char == '.' || char == '?' || char == '!') {
        HapticFeedback.selectionClick();
      }
      await Future<void>.delayed(stepDuration);
    }
  }
}
