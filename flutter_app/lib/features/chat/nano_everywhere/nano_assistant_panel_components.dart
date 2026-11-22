library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'nano_ai_models.dart';

/// Tarjetas de respuestas en cristal líquido translúcido con alto contraste.
///
/// Utiliza [AdaptiveMarkdownRenderer] para que cualquier respuesta con listas,
/// bloques de código o tablas emitida en el asistente flotante Nano Everywhere
/// se adapte automáticamente al ancho del panel sin fragmentar palabras.
class NanoAssistantAnswersView extends StatelessWidget {
  const NanoAssistantAnswersView({
    super.key,
    required this.answers,
    this.onSpeak,
  });
  final List<NanoAnswer> answers;
  final ValueChanged<String>? onSpeak;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final answer in answers)
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: .65),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (answer.ok)
                AdaptiveMarkdownRenderer(data: answer.text, selectable: true)
              else
                SelectableText(
                  'No pude generar una respuesta. Revisa la conexión e inténtalo de nuevo.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13.5,
                    height: 1.48,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onSpeak != null && answer.ok)
                    IconButton(
                      tooltip: 'Leer o detener respuesta',
                      onPressed: () => onSpeak!(answer.text),
                      icon: const Icon(Icons.volume_up_outlined, size: 18),
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Copiar',
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    onPressed: !answer.ok
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: answer.text));
                            HapticFeedback.lightImpact();
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
    ],
  );
}

/// Píldora limpia de estado del asistente (progreso, aviso o error sin neón).
class NanoAssistantStatusPill extends StatelessWidget {
  const NanoAssistantStatusPill({
    super.key,
    required this.text,
    required this.busy,
    required this.isError,
  });
  final String text;
  final bool busy, isError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fg = isError ? colors.error : colors.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isError
            ? colors.errorContainer.withValues(alpha: 0.45)
            : colors.surfaceContainerHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError
              ? colors.error.withValues(alpha: 0.35)
              : colors.outlineVariant.withValues(alpha: 0.45),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          if (busy)
            SizedBox.square(
              dimension: 13,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: colors.primary,
              ),
            )
          else
            Icon(
              isError
                  ? Icons.info_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 15,
              color: fg,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
