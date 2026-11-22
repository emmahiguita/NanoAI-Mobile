import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Barra de accesorios y atajos táctiles de edición para el Terminal CLI.
///
/// QUÉ HACE:
/// Facilita escribir, navegar historial (↑/↓), mover cursor (←/→),
/// borrar (⌫), pegar portapapeles e insertar comandos frecuentes en móviles.
class TerminalCommandAccessoryBar extends StatelessWidget {
  final VoidCallback? onHistoryPrev;
  final VoidCallback? onHistoryNext;
  final VoidCallback? onDeleteChar;
  final ValueChanged<int>? onMoveCursor;
  final VoidCallback? onInterrupt;
  final ValueChanged<String>? onInsertSnippet;
  final TextEditingController controller;

  const TerminalCommandAccessoryBar({
    super.key,
    required this.controller,
    this.onHistoryPrev,
    this.onHistoryNext,
    this.onDeleteChar,
    this.onMoveCursor,
    this.onInterrupt,
    this.onInsertSnippet,
  });

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final clip = data?.text;
    if (clip != null && clip.isNotEmpty && onInsertSnippet != null) {
      onInsertSnippet!(clip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget chip({
      required Widget child,
      required VoidCallback? onTap,
      String? tooltip,
      Color? bg,
      Color? fg,
    }) {
      final button = Material(
        color: bg ?? (isDark ? colors.glass200.withValues(alpha: 0.15) : colors.surfaceVariant.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            child: IconTheme(
              data: IconThemeData(
                size: 14,
                color: fg ?? colors.onSurface,
              ),
              child: DefaultTextStyle(
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg ?? colors.onSurface,
                ),
                child: child,
              ),
            ),
          ),
        ),
      );
      return tooltip != null ? Tooltip(message: tooltip, child: button) : button;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip(
            tooltip: 'Comando anterior',
            onTap: onHistoryPrev,
            child: const Icon(CupertinoIcons.arrow_up),
          ),
          const SizedBox(width: 5),
          chip(
            tooltip: 'Comando siguiente',
            onTap: onHistoryNext,
            child: const Icon(CupertinoIcons.arrow_down),
          ),
          const SizedBox(width: 8),
          chip(
            tooltip: 'Mover cursor a la izquierda',
            onTap: onMoveCursor != null ? () => onMoveCursor!(-1) : null,
            child: const Icon(CupertinoIcons.arrow_left),
          ),
          const SizedBox(width: 5),
          chip(
            tooltip: 'Mover cursor a la derecha',
            onTap: onMoveCursor != null ? () => onMoveCursor!(1) : null,
            child: const Icon(CupertinoIcons.arrow_right),
          ),
          const SizedBox(width: 8),
          chip(
            tooltip: 'Borrar hacia atrás',
            onTap: onDeleteChar,
            child: const Icon(CupertinoIcons.delete_left),
          ),
          const SizedBox(width: 5),
          chip(
            tooltip: 'Pegar desde portapapeles',
            onTap: _pasteFromClipboard,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.doc_on_clipboard, size: 13),
                SizedBox(width: 4),
                Text('Pegar'),
              ],
            ),
          ),
          const SizedBox(width: 8),
          chip(
            tooltip: 'Interrumpir (Ctrl+C)',
            fg: colors.error,
            onTap: onInterrupt,
            child: const Text('Ctrl+C'),
          ),
          const SizedBox(width: 5),
          chip(
            tooltip: 'Tabulación / Autocompletar',
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('\t') : null,
            child: const Text('Tab'),
          ),
          const SizedBox(width: 8),
          chip(
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('clear') : null,
            child: const Text('clear'),
          ),
          const SizedBox(width: 5),
          chip(
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('ls -la') : null,
            child: const Text('ls -la'),
          ),
          const SizedBox(width: 5),
          chip(
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('cd ..') : null,
            child: const Text('cd ..'),
          ),
          const SizedBox(width: 5),
          chip(
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('help') : null,
            child: const Text('help'),
          ),
          const SizedBox(width: 5),
          chip(
            onTap: onInsertSnippet != null ? () => onInsertSnippet!('agy ') : null,
            fg: colors.primary,
            child: const Text('agy'),
          ),
        ],
      ),
    );
  }
}
