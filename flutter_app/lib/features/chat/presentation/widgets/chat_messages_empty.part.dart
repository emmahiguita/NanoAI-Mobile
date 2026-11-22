part of 'chat_messages.dart';

/// Da la bienvenida y mantiene los accesos al motor y las tareas sugeridas.
class EmptyChat extends ConsumerWidget {
  const EmptyChat({
    super.key,
    required this.engineOnline,
    required this.hasModel,
    required this.onSuggestion,
    required this.onRetry,
    required this.onGoModels,
    this.cloudProvider,
  });

  final bool engineOnline;
  final bool hasModel;
  final String? cloudProvider;
  final ValueChanged<String> onSuggestion;
  final VoidCallback onRetry;
  final VoidCallback onGoModels;

  /// Se centra en pantallas amplias y permite desplazarse con el teclado abierto.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final generating = ref.watch(
      chatProvider.select((state) => state.generating),
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: NanoSpacing.xl,
          vertical: NanoSpacing.lg,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              Text(
                '¿En qué te ayudo?',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: NanoSpacing.xl),
              if (cloudProvider == null && (!engineOnline || !hasModel))
                _EmptyChatEngineStatus(
                  engineOnline: engineOnline,
                  hasModel: hasModel,
                  onRetry: onRetry,
                  onGoModels: onGoModels,
                )
              else if (!generating)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: const Text('Ideas para empezar'),
                  children: [
                    _EmptyChatQuickActionGrid(onSuggestion: onSuggestion),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
