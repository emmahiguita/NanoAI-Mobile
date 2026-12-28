// QUÉ: entrada Liquid Glass con enviar, voz y cancelación reales.
// CÓMO: una superficie translúcida y botones semánticos de 48 píxeles.
// POR QUÉ: integra la escritura al dock iOS sin alterar callbacks ni foco.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nano_input_tool_controls.dart';

class NanoNavSearchInputRow extends StatelessWidget {
  const NanoNavSearchInputRow({
    super.key,
    required this.brightness,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.hasText,
    required this.onAttach,
    required this.onSubmitted,
    required this.onClear,
    required this.onVoice,
    this.onVoiceConversation,
    this.voiceConversationActive = false,
    required this.listening,
    required this.compact,
    this.transparent = false,
    this.processing = false,
    this.onStop,
    this.submitLabel = 'Enviar',
    this.toolControls,
  });

  final Brightness brightness;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String submitLabel;
  final NanoInputToolControls? toolControls;
  final bool hasText;
  final bool listening;
  final bool compact;
  final bool transparent;
  final bool processing;
  final VoidCallback? onAttach;
  final VoidCallback? onVoice;
  final VoidCallback? onVoiceConversation;
  final VoidCallback? onStop;
  final bool voiceConversationActive;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onClear;

  /// Integra la escritura sin un segundo marco dentro del cristal del dock.
  /// Conserva foco, adjuntos y callbacks de envío, voz y cancelación existentes.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // La carcasa del dock ya filtra el fondo. Una segunda lente aquí
    // duplicaba el desenfoque y lavaba el texto, especialmente en gris.
    return Material(
      color: colors.surface.withValues(alpha: transparent ? .10 : .20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          // El + permanece separado del componente activo en todos los estados.
          if (onAttach != null && (!hasText || toolControls != null))
            Builder(
              builder: (anchor) => _action(
                anchor,
                CupertinoIcons.add,
                'Adjuntos y complementos',
                processing
                    ? null
                    : toolControls != null
                    ? () => (toolControls!.onAdd ?? toolControls!.onOptions)(
                        anchor,
                      )
                    : onAttach,
              ),
            ),
          if (toolControls case final tools? when tools.selected)
            NanoInputToolButton(controls: tools, enabled: !processing),
          // Conserva el campo cuando los controles de adjuntos y envío cambian.
          Expanded(
            key: const ValueKey('nano-writing-field'),
            child: TextField(
              controller: controller,
              readOnly: processing,
              focusNode: focusNode,
              onSubmitted: processing ? null : onSubmitted,
              textInputAction: toolControls != null
                  ? TextInputAction.send
                  : TextInputAction.search,
              minLines: 1,
              maxLines: compact ? 2 : 5,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
              ),
              cursorColor: colors.primary,
              decoration: InputDecoration(
                hintText: hint,
                hintMaxLines: 1,
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (hasText &&
              toolControls == null &&
              MediaQuery.sizeOf(context).width >= 340)
            _action(context, CupertinoIcons.xmark_circle_fill, 'Borrar texto', onClear),
          if (processing)
            _action(
              context,
              CupertinoIcons.stop_fill,
              'Detener ejecución',
              onStop,
              color: colors.error,
            )
          else ...[
            if (listening)
              _action(
                context,
                CupertinoIcons.stop_fill,
                'Detener voz',
                onVoice,
                color: colors.error,
              ),
            if (hasText)
              _action(
                context,
                CupertinoIcons.arrow_up,
                submitLabel,
                onSubmitted == null ? null : () => onSubmitted!(controller.text),
              )
            else if (!listening) ...[
              _action(
                context,
                CupertinoIcons.mic_fill,
                'Dictar por voz',
                onVoice,
              ),
              if (onVoiceConversation != null)
                _action(
                  context,
                  voiceConversationActive
                      ? CupertinoIcons.stop_fill
                      : CupertinoIcons.waveform,
                  voiceConversationActive ? 'Detener modo voz' : 'Modo voz',
                  onVoiceConversation,
                  color: voiceConversationActive ? colors.error : null,
                ),
            ],
            if (listening && voiceConversationActive && onVoiceConversation != null)
              _action(
                context,
                CupertinoIcons.stop_fill,
                'Detener modo voz',
                onVoiceConversation,
                color: colors.error,
              ),
          ],
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback? action, {
    Color? color,
  }) => Semantics(
    button: true,
    label: label,
    child: IconButton(
      onPressed: action,
      icon: Icon(icon, size: 20),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      color: color ?? Theme.of(context).colorScheme.primary,
    ),
  );
}
