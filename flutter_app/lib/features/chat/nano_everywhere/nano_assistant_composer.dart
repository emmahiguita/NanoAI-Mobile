import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
export 'nano_assistant_header.dart';

/// Editor único del flotante. La acción se habilita con texto, salvo lectura de
/// pantalla. Detener ocupa su mismo lugar; no se duplican acciones inferiores.
class NanoAssistantComposer extends StatelessWidget {
  const NanoAssistantComposer({
    super.key,
    required this.input,
    required this.isListening,
    required this.audioLevel,
    required this.onVoice,
    required this.onSend,
    required this.onCancel,
    this.onAdd,
    this.hintText,
    this.compact = false,
    this.busy = false,
    this.screenReaderMode = false,
    this.actionLabel = 'Ejecutar',
  });
  final TextEditingController input;
  final bool isListening, compact, busy, screenReaderMode;
  final ValueListenable<double> audioLevel;
  final VoidCallback? onVoice;
  final VoidCallback onSend, onCancel;
  final ValueChanged<BuildContext>? onAdd;
  final String? hintText;
  final String actionLabel;

  /// Usa la paleta compartida y un fondo ligero, sin otro filtro de desenfoque.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
        child: Row(
          children: [
            if (onAdd != null && !screenReaderMode)
              Builder(
                builder: (anchor) => IconButton(
                  constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Adjuntos y complementos',
                  onPressed: busy || isListening ? null : () => onAdd!(anchor),
                  icon: const Icon(Icons.add_rounded, size: 20),
                ),
              ),
            Expanded(
              child: screenReaderMode
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Text(
                        'Texto accesible de la app activa',
                        style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
                      ),
                    )
                  : TextField(
                      controller: input,
                      readOnly: busy || isListening,
                      minLines: 1,
                      maxLines: compact ? 2 : 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: busy || isListening ? null : (_) => onSend(),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: colors.onSurface, fontSize: 13.5),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: hintText ?? 'Escribe una instrucción…',
                        hintMaxLines: 1,
                        hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 13.5),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                    ),
            ),
            if (onVoice != null && !screenReaderMode)
              ValueListenableBuilder<double>(
                valueListenable: audioLevel,
                builder: (context, level, _) {
                  final pulse = isListening
                      ? 1.0 + (level.clamp(0.0, 1.0) * 0.14)
                      : 1.0;
                  return Transform.scale(
                    scale: pulse,
                    child: IconButton(
                      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      tooltip: isListening ? 'Detener dictado' : 'Dictar por voz',
                      onPressed: busy ? null : onVoice,
                      style: isListening
                          ? IconButton.styleFrom(
                              backgroundColor: colors.primary.withValues(
                                alpha: 0.14,
                              ),
                              foregroundColor: colors.primary,
                            )
                          : null,
                      icon: Icon(
                        isListening
                            ? Icons.mic_rounded
                            : Icons.mic_none_rounded,
                        size: 20,
                        color: isListening
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: input,
              builder: (context, value, _) {
                final btnSize = compact ? 36.0 : 40.0;
                return IconButton.filled(
                  tooltip: busy ? 'Solicitar detención' : actionLabel,
                  onPressed: isListening
                      ? null
                      : busy
                      ? onCancel
                      : screenReaderMode || value.text.trim().isNotEmpty
                      ? onSend
                      : null,
                  style: IconButton.styleFrom(
                    minimumSize: Size(btnSize, btnSize),
                    maximumSize: Size(btnSize, btnSize),
                    padding: EdgeInsets.zero,
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                  ),
                  icon: Icon(
                    busy ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                    size: 19,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
