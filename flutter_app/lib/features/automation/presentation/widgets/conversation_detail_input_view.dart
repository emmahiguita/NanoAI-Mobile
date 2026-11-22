part of 'conversation_detail_sheet.dart';

/// [ConversationDetailInputView] — Estructura inferior iOS Liquid Glass translúcida y limpia.
extension ConversationDetailInputView on _ConversationDetailSheetState {
  Widget _buildBottomActionBar(AutomationVisualPalette visual) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return MessagingChatComposerSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSuggestionActions(visual, isLandscape: isLandscape),
          _buildComposerRow(visual),
        ],
      ),
    );
  }
}
