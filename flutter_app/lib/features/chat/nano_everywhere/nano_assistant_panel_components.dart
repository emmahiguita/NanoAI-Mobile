library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'nano_ai_models.dart';

/// Tarjetas de respuesta del asistente en Material 3 Expressive + Liquid Glass.
///
/// QUÉ HACE:
/// Muestra las respuestas generadas por la IA con formato Markdown adaptable,
/// selección de texto, botón de lectura en voz alta y copiado al portapapeles.
///
/// CÓMO FUNCIONA:
/// Renderiza el cuerpo mediante [AdaptiveMarkdownRenderer] y usa `Semantics` en
/// lugar de `Tooltip` para eliminar cualquier riesgo de error `"No Overlay"`.
///
/// POR QUÉ EXISTE:
/// Garantiza lectura cómoda en vertical y horizontal con tipografía móvil `Inter` (< 170 líneas).
class NanoAssistantAnswersView extends StatelessWidget {
  const NanoAssistantAnswersView({
    super.key,
    required this.answers,
    this.onSpeak,
  });

  final List<NanoAnswer> answers;
  final ValueChanged<String>? onSpeak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final answer in answers)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.65),
                width: 0.85,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (answer.ok)
                  AdaptiveMarkdownRenderer(data: answer.text, selectable: true)
                else
                  SelectableText(
                    'No pude generar una respuesta. Revisa la conexión e inténtalo de nuevo.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: scheme.onSurface,
                      fontSize: 13.2,
                      height: 1.46,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                const SizedBox(height: 4),
                // Acciones compactas de respuesta con Semantics accesible (cero No Overlay).
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onSpeak != null && answer.ok)
                      Semantics(
                        button: true,
                        label: 'Escuchar o detener respuesta',
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            onSpeak!(answer.text);
                          },
                          icon: Icon(
                            Icons.volume_up_rounded,
                            size: 17,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    Semantics(
                      button: true,
                      label: 'Copiar respuesta',
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.copy_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        onPressed: !answer.ok
                            ? null
                            : () {
                                Clipboard.setData(ClipboardData(text: answer.text));
                                HapticFeedback.lightImpact();
                              },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Píldora expresiva de estado del asistente (actividad en progreso, confirmación o error).
///
/// QUÉ HACE:
/// Informa visualmente qué está haciendo Nano sin ocupar espacio excesivo en pantallas pequeñas.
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
      decoration: BoxDecoration(
        color: isError
            ? colors.errorContainer.withValues(alpha: 0.45)
            : colors.surfaceContainerHigh.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(14),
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
              isError ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
              size: 15,
              color: fg,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.8,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
