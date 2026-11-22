import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../keyboard_mapper.dart';

/// Barra de accesorios táctiles compacta para terminal interactiva (CLI y Linux).
///
/// Cada tecla envía la entrada literal que espera la PTY para que la
/// aplicación interactiva decida cómo responder.
class TerminalKeysRow extends StatelessWidget {
  final ValueChanged<List<int>> onWriteBytes;
  final VoidCallback onEnter;
  /// Reduce la altura de la tira de teclas (32dp vs 38dp) en modo horizontal/compacto.
  final bool compact;

  const TerminalKeysRow({
    super.key,
    required this.onWriteBytes,
    required this.onEnter,
    this.compact = false,
  });

  static const _keys = [
    ('Enter', LogicalKeyboardKey.enter, false),
    ('Esc', LogicalKeyboardKey.escape, false),
    ('↑', LogicalKeyboardKey.arrowUp, false),
    ('↓', LogicalKeyboardKey.arrowDown, false),
    ('←', LogicalKeyboardKey.arrowLeft, false),
    ('→', LogicalKeyboardKey.arrowRight, false),
    ('Tab', LogicalKeyboardKey.tab, false),
    ('Ctrl+C', LogicalKeyboardKey.keyC, true),
    ('Ctrl+D', LogicalKeyboardKey.keyD, true),
    ('RePág', LogicalKeyboardKey.pageUp, false),
    ('AvPág', LogicalKeyboardKey.pageDown, false),
  ];

  /// Delega Enter al editor y comparte con el teclado físico el mapa de teclas.
  void _press(LogicalKeyboardKey key, bool control) {
    if (key == LogicalKeyboardKey.enter) {
      onEnter();
      return;
    }
    final bytes = const KeyboardMapper().keyToPtyBytes(key, ctrl: control);
    if (bytes != null) onWriteBytes(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: compact ? 32 : 38,
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: compact ? 2 : 3),
      decoration: BoxDecoration(
        color: isDark
            ? scheme.surfaceContainerLowest.withValues(alpha: 0.65)
            : scheme.surfaceContainerHigh,
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.7),
            width: 1.0,
          ),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: _keys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 5),
        itemBuilder: (context, index) {
          final (label, key, control) = _keys[index];
          final highlight = key == LogicalKeyboardKey.enter;

          // Tokens Material 3 Expressive con contraste semántico en claro y oscuro.
          final Color keyBackground;
          final Color keyBorder;
          final Color textColor;

          if (highlight) {
            if (isDark) {
              keyBackground = scheme.primary.withValues(alpha: 0.28);
              keyBorder = scheme.primary.withValues(alpha: 0.50);
              textColor = scheme.primary;
            } else {
              keyBackground = scheme.primary;
              keyBorder = scheme.primary;
              textColor = scheme.onPrimary;
            }
          } else {
            if (isDark) {
              keyBackground = scheme.surfaceContainerHigh.withValues(alpha: 0.65);
              keyBorder = scheme.outlineVariant.withValues(alpha: 0.35);
              textColor = scheme.onSurface;
            } else {
              keyBackground = scheme.surfaceContainerLowest;
              keyBorder = scheme.outlineVariant;
              textColor = scheme.onSurface;
            }
          }

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () => _press(key, control),
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: keyBackground,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: keyBorder, width: 0.8),
                ),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
