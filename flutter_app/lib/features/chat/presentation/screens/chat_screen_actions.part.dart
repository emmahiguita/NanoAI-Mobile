part of 'chat_screen.dart';

/// Controles superiores de la cabecera del Chat:
/// `[☰] [Modelo ▼]` en el centro y `[Nuevo chat] [⋮]` a la derecha.
extension _ChatScreenActions on _ChatScreenState {
  /// Centro de cabecera sin título redundante para dar espacio al modelo.
  Widget _chatHeaderCenter() => Row(
    children: [
      Semantics(
        button: true,
        label: 'Historial y opciones',
        child: IconButton(
          tooltip: 'Historial y opciones',
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: const Icon(CupertinoIcons.line_horizontal_3, size: 20),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      ),
      const SizedBox(width: 2),
      const Flexible(child: ChatModelSelectorPill()),
    ],
  );

  Widget _chatActions(ChatState state, ChatNotifier notifier) => Semantics(
    button: true,
    label: 'Nueva conversación',
    child: IconButton(
      tooltip: 'Nueva conversación',
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: const Icon(CupertinoIcons.square_pencil, size: 19),
      onPressed: state.generating || state.messages.isEmpty
          ? null
          : () => _startNewConversation(notifier),
    ),
  );
}
