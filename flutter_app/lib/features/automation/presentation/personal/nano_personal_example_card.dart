import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../personal_agent/domain/persona_example.dart';
import '../automation_visual_theme.dart';
import '../widgets/nano_corner_menu.dart';
import 'nano_personal_example_responses.dart';

/// Presenta el disparador, sus respuestas y acciones en el ancho disponible.
class NanoPersonalExampleCard extends StatelessWidget {
  const NanoPersonalExampleCard({
    super.key,
    required this.example,
    this.onToggleEnabled,
    this.onEdit,
    this.onAddResponse,
    this.onDelete,
  });

  final PersonaExample example;
  final ValueChanged<bool>? onToggleEnabled;
  final VoidCallback? onEdit, onAddResponse, onDelete;

  /// Deja el interruptor visible y agrupa las acciones del diálogo en la esquina.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final colors = Theme.of(context).colorScheme;
    final responses = example.responseOptions;
    final variants = example.incomingVariants
        .where((variant) => variant != example.displayTrigger)
        .toList(growable: false);
    final category = example.category.split('·').first.trim();
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _CategoryLabel(category: category),
                    Text(
                      '${responses.length} ${responses.length == 1 ? 'respuesta' : 'respuestas'}',
                      style: textTheme.bodySmall?.copyWith(
                        color: visual.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: 'Usar este diálogo',
                child: Switch.adaptive(
                  value: example.enabled,
                  onChanged: onToggleEnabled,
                ),
              ),
              NanoCornerMenu<VoidCallback>(
                tooltip: 'Acciones del diálogo',
                enabled:
                    onEdit != null || onAddResponse != null || onDelete != null,
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: onEdit,
                    enabled: onEdit != null,
                    child: const Text('Editar'),
                  ),
                  PopupMenuItem(
                    value: onAddResponse,
                    enabled: onAddResponse != null,
                    child: const Text('Agregar respuesta'),
                  ),
                  PopupMenuItem(
                    value: onDelete,
                    enabled: onDelete != null,
                    child: Text(
                      'Eliminar',
                      style: TextStyle(
                        color: onDelete == null ? null : colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          _TriggerText(trigger: example.displayTrigger, variants: variants),
          const SizedBox(height: 10),
          Divider(height: 1, color: colors.outlineVariant),
          const SizedBox(height: 10),
          NanoPersonalExampleResponses(responses: responses),
          const SizedBox(height: 4),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

/// Distingue la categoría con el acento de Nano sin forzar una sola línea.
class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Text(
      category,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        color: visual.textMuted,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Da al disparador y a sus variantes todo el espacio de texto de la tarjeta.
class _TriggerText extends StatelessWidget {
  const _TriggerText({required this.trigger, required this.variants});

  final String trigger;
  final List<String> variants;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          CupertinoIcons.chat_bubble_text,
          color: visual.textMuted,
          size: 16,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trigger,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: visual.text,
                ),
              ),
              if (variants.isNotEmpty)
                Text(
                  'O también: “${variants.take(2).join('”, “')}”${variants.length > 2 ? '…' : ''}',
                  style: TextStyle(color: visual.textMuted, fontSize: 12),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
