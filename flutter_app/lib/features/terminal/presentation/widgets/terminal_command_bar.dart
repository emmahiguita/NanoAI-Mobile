import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'terminal_command_accessory_bar.dart';

/// Barra de comandos inferior del Terminal estilo iOS / Liquid Glass.
///
/// Provee captura ágil de comandos, multilínea adaptativa, borrado fácil
/// y tira de accesorios táctiles para navegación e inserción rápida en móviles.
class TerminalCommandBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmit;
  final VoidCallback? onHistoryPrev;
  final VoidCallback? onHistoryNext;
  final VoidCallback? onDeleteChar;
  final ValueChanged<int>? onMoveCursor;
  final VoidCallback? onInterrupt;
  final ValueChanged<String>? onInsertSnippet;
  /// En modo horizontal/compacto oculta la fila accesoria duplicada y limita líneas.
  final bool compact;
  /// Oculta accesorios cuando PTY ya muestra su fila única `TerminalKeysRow`.
  final bool hideAccessories;

  const TerminalCommandBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    this.onHistoryPrev,
    this.onHistoryNext,
    this.onDeleteChar,
    this.onMoveCursor,
    this.onInterrupt,
    this.onInsertSnippet,
    this.compact = false,
    this.hideAccessories = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<NanoThemeExtension>()!.colors;
    final isDark = theme.brightness == Brightness.dark;
    final platform = theme.platform;
    final isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, compact ? 1 : 2, 12, compact ? 4 : 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En escritorio el teclado físico cubre flechas/Ctrl+C; en PTY ya existe TerminalKeysRow.
          if (!compact && !isDesktop && !hideAccessories) ...[
            TerminalCommandAccessoryBar(
              controller: controller,
              onHistoryPrev: onHistoryPrev,
              onHistoryNext: onHistoryNext,
              onDeleteChar: onDeleteChar,
              onMoveCursor: onMoveCursor,
              onInterrupt: onInterrupt,
              onInsertSnippet: onInsertSnippet,
            ),
            const SizedBox(height: 3),
          ],
          GlassSurface(
            radius: 28,
            blur: 28,
            opacity: isDark ? 0.42 : 0.62,
            borderWidth: 0.0,
            interactive: false,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.none,
                        minLines: 1,
                        maxLines: compact ? 2 : 4,
                        keyboardType: TextInputType.text,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14.5,
                          color: colors.onSurface,
                        ),
                        cursorColor: colors.primary,
                        textInputAction: TextInputAction.send,
                        onEditingComplete: controller.clearComposing,
                        onSubmitted: onSubmit,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: platform == TargetPlatform.windows
                              ? 'Comando PowerShell, agy o @bot…'
                              : 'Comando Linux, agy, @bot o Enter vacío…',
                          hintStyle: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            color: colors.onSurfaceVariant.withValues(alpha: 0.70),
                          ),
                          prefixIcon: Icon(
                            CupertinoIcons.chevron_right,
                            size: 16,
                            color: colors.primary,
                          ),
                          suffixIcon: hasText
                              ? IconButton(
                                  tooltip: 'Limpiar texto',
                                  onPressed: controller.clear,
                                  icon: const Icon(CupertinoIcons.xmark, size: 16),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Material(
                        color: hasText
                            ? colors.primary
                            : colors.surfaceVariant.withValues(alpha: 0.45),
                        shape: const CircleBorder(),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => onSubmit(controller.text),
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              CupertinoIcons.arrow_up,
                              size: 18,
                              color: hasText ? Colors.white : colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
