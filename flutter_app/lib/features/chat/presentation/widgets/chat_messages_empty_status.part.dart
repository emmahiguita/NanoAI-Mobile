part of 'chat_messages.dart';

/// Muestra una sola acción cuando el chat necesita preparar el motor local.
class _EmptyChatEngineStatus extends StatelessWidget {
  const _EmptyChatEngineStatus({
    required this.engineOnline,
    required this.hasModel,
    required this.onRetry,
    required this.onGoModels,
  });

  final bool engineOnline;
  final bool hasModel;
  final VoidCallback onRetry;
  final VoidCallback onGoModels;

  @override
  Widget build(BuildContext context) {
    if (engineOnline && hasModel) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: engineOnline ? onGoModels : onRetry,
      icon: Icon(engineOnline ? CupertinoIcons.cube_box : CupertinoIcons.power),
      label: Text(engineOnline ? 'Elegir modelo local' : 'Iniciar motor local'),
    );
  }
}
