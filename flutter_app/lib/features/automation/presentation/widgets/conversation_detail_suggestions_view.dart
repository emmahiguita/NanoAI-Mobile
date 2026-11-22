part of 'conversation_detail_sheet.dart';

/// Vista de chips de opciones de respuesta generadas por el modelo local.
///
/// - **QUÉ HACE:** Muestra las 2 o 3 opciones naturales propuestas por Nano
///   para que el usuario elija cuál colocar en el compositor antes de enviar.
/// - **CÓMO FUNCIONA:** Renderiza un `Wrap` adaptable (Material 3 Expressive)
///   donde cada `ActionChip` incluye un adelanto legible de la respuesta.
/// - **POR QUÉ:** Permite distinguir visualmente cada opción de un vistazo,
///   tanto en modo vertical como en modo horizontal compacto.
extension ConversationDetailSuggestionsView on _ConversationDetailSheetState {
  /// Construye la barra de sugerencias adaptable a orientación vertical/horizontal.
  Widget _buildSuggestionActions(
    AutomationVisualPalette visual, {
    required bool isLandscape,
  }) {
    if (_suggestions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(bottom: isLandscape ? 4 : 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var index = 0; index < _suggestions.length; index++)
            _buildSuggestionChip(visual, index, isLandscape: isLandscape),
          IconButton(
            tooltip: 'Cerrar sugerencias',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              HapticFeedback.lightImpact();
              _safeSetState(() => _suggestions = const []);
            },
            icon: Icon(CupertinoIcons.xmark, size: 17, color: visual.textMuted),
          ),
        ],
      ),
    );
  }

  /// Construye un texto flotante 3D azul animado sin borde con el mensaje completo de la opción.
  Widget _buildSuggestionChip(
    AutomationVisualPalette visual,
    int index, {
    required bool isLandscape,
  }) {
    final text = _suggestions[index].trim();
    final selected = _inputController.text.trim() == text;
    final fullText = text.replaceAll(RegExp(r'\s+'), ' ');

    return NanoFloatingSuggestionText(
      label: 'Opción ${index + 1} · $fullText',
      semanticsLabel: 'Opción ${index + 1}: $text',
      selected: selected,
      isDark: visual.isDark,
      isLandscape: isLandscape,
      onPressed: () {
        HapticFeedback.selectionClick();
        _typewriterInjectText(text);
      },
    );
  }
}
