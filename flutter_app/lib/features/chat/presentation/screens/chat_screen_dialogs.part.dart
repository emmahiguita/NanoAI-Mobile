part of 'chat_screen.dart';

extension _ChatScreenDialogs on _ChatScreenState {
  /// Pide confirmación antes de vaciar el chat activo.
  Future<void> _showClearDialog(ChatNotifier notifier) async {
    final confirmed = await _confirmChatAction(
      title: '¿Limpiar conversación?',
      message: 'Se eliminarán los mensajes de esta conversación.',
      action: 'Limpiar',
      destructive: true,
    );
    if (confirmed && mounted && !ref.read(chatProvider).generating) {
      await notifier.clear();
    }
  }

  /// Pide confirmación antes de eliminar el mensaje seleccionado.
  Future<void> _showDeleteDialog(
    ChatNotifier notifier,
    ChatMessage message,
  ) async {
    final confirmed = await _confirmChatAction(
      title: '¿Eliminar mensaje?',
      message: 'El mensaje se quitará de esta conversación.',
      action: 'Eliminar',
      destructive: true,
    );
    if (confirmed && mounted && !ref.read(chatProvider).generating) {
      notifier.delete(message.id);
    }
  }

  /// Resuelve la solicitud de herramienta solo si sigue pendiente al cerrar.
  Future<void> _showToolConfirmDialog(String tool) async {
    final description = ref.read(chatProvider).pendingToolDescription;
    final approved = await _confirmChatAction(
      title: 'Permitir acción',
      message: [
        tool,
        if (description?.isNotEmpty ?? false) description!,
      ].join('\n\n'),
      action: 'Permitir',
    );
    if (!mounted) return;
    final state = ref.read(chatProvider);
    if (state.pendingTool != tool ||
        state.pendingToolDescription != description) {
      return;
    }
    final notifier = ref.read(chatProvider.notifier);
    if (approved) {
      await notifier.approvePendingTool();
    } else {
      await notifier.rejectPendingTool();
    }
  }

  /// Usa el diálogo modal Glass de Nano para permisos y acciones destructivas.
  Future<bool> _confirmChatAction({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await NanoGlassDialog.show<bool>(
      context: context,
      title: title,
      icon: destructive
          ? CupertinoIcons.exclamationmark_triangle_fill
          : CupertinoIcons.shield_lefthalf_fill,
      iconColor: destructive ? scheme.error : scheme.primary,
      content: Text(
        message,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          height: 1.45,
          color: scheme.onSurface,
        ),
      ),
      actionsBuilder: (dialogContext) {
        final dialogScheme = Theme.of(dialogContext).colorScheme;
        return [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: dialogScheme.error,
                    foregroundColor: dialogScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(action),
          ),
        ];
      },
    );
    return confirmed ?? false;
  }
}
