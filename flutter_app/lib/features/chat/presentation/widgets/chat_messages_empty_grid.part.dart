part of 'chat_messages.dart';

/// Muestra tareas del chat como accesos que se ajustan al ancho disponible.
class _EmptyChatQuickActionGrid extends StatelessWidget {
  const _EmptyChatQuickActionGrid({required this.onSuggestion});

  final void Function(String) onSuggestion;

  /// Conserva los prompts y deja que el texto ampliado ocupe varias líneas.
  @override
  Widget build(BuildContext context) {
    final tone = Theme.of(context).colorScheme.onSurfaceVariant;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: NanoSpacing.sm,
      runSpacing: NanoSpacing.xs,
      children: [
        _QuickCard(
          icon: CupertinoIcons.battery_charging,
          iconColor: tone,
          title: 'Estado del dispositivo',
          onTap: () =>
              onSuggestion('¿Cómo está la batería y el hardware del teléfono?'),
        ),
        _QuickCard(
          icon: CupertinoIcons.gauge,
          iconColor: tone,
          title: 'Rendimiento',
          onTap: () => onSuggestion(
            'Realiza una prueba de estrés y análisis de rendimiento de inferencia. '
            'Organiza los resultados en una tabla comparativa con métricas de RAM, CPU y TPS.',
          ),
        ),
        _QuickCard(
          icon: CupertinoIcons.doc_text,
          iconColor: tone,
          title: 'Informe en PDF',
          onTap: () => onSuggestion(
            'Genera un informe técnico completo y estructurado sobre el estado actual del dispositivo, '
            'con tablas detalladas de arquitectura y almacenamiento, listo para exportar a PDF.',
          ),
        ),
        _QuickCard(
          icon: CupertinoIcons.flowchart,
          iconColor: tone,
          title: 'Diagrama de arquitectura',
          onTap: () => onSuggestion(
            'Explica la arquitectura del runtime de NanoAI (Flutter, Binder/SAF, nanortime, llama.cpp) '
            'e incluye un diagrama en bloque de código ```mermaid.',
          ),
        ),
      ],
    );
  }
}
