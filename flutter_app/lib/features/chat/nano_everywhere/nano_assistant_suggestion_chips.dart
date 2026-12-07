import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Píldoras Material 3 Expressive con opciones contextuales para responder con 1 toque.
///
/// QUÉ HACE:
/// Muestra sugerencias dinámicas debajo de cada respuesta para continuar la conversación
/// sin escribir manualmente ni usar frases estáticas.
///
/// CÓMO FUNCIONA:
/// - Toque simple (`onSelected`): envía o aplica la respuesta sugerida con feedback háptico.
/// - Pulsación larga (`onEditDraft`): coloca el texto en el campo de entrada para editarlo.
/// - Usa `Semantics` en lugar de `Tooltip` para garantizar cero errores `"No Overlay"`.
///
/// POR QUÉ EXISTE:
/// Aplica SRP separando las opciones interactivas de las filas multimedia (< 120 líneas).
class NanoAssistantSuggestionChips extends StatelessWidget {
  const NanoAssistantSuggestionChips({
    super.key,
    required this.suggestions,
    required this.onSelected,
    this.onEditDraft,
    this.enabled = true,
    this.compact = false,
  });

  final List<String> suggestions;
  final ValueChanged<String> onSelected;
  final ValueChanged<String>? onEditDraft;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: compact ? 5 : 6,
      runSpacing: compact ? 4 : 6,
      children: suggestions.map((option) {
        return Semantics(
          button: true,
          label: 'Responder: $option',
          child: Material(
            color: scheme.secondaryContainer.withValues(alpha: 0.62),
            shape: StadiumBorder(
              side: BorderSide(
                color: scheme.primary.withValues(alpha: 0.28),
                width: 0.8,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: !enabled
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onSelected(option);
                    },
              onLongPress: !enabled || onEditDraft == null
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      onEditDraft!(option);
                    },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 9 : 11,
                  vertical: compact ? 5 : 6.5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.reply_rounded,
                      size: compact ? 12.5 : 13.5,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        option,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: compact ? 11.0 : 11.8,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}
