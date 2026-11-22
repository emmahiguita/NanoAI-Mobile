import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_extra_keys_bar.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

import 'vnc_keyboard_controller.dart';

/// Barra flotante de entrada de texto en vivo para Linux + teclas PC extra.
///
/// Se adapta en densidad y tamaño tipográfico para modo horizontal (`isLandscape`)
/// sin invadir el framebuffer cuando el teclado IME está abierto.
class VncKeyboardBar extends StatelessWidget {
  final NanoColors colors;
  final bool isLandscape;
  final VncClient? client;
  final VncKeyboardController kb;
  final VoidCallback onToggleCtrl;
  final VoidCallback onToggleAlt;
  final VoidCallback onToggleShift;
  final VoidCallback onToggleSuper;
  final VoidCallback onHideKeyboard;

  const VncKeyboardBar({
    super.key,
    required this.colors,
    required this.isLandscape,
    required this.client,
    required this.kb,
    required this.onToggleCtrl,
    required this.onToggleAlt,
    required this.onToggleShift,
    required this.onToggleSuper,
    required this.onHideKeyboard,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF070A11).withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(color: colors.chromeActive.withValues(alpha: 0.35), width: 1),
        ),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 16)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isLandscape ? 8 : 10,
              vertical: isLandscape ? 3 : 6,
            ),
            color: Colors.white.withValues(alpha: 0.04),
            child: Row(
              children: [
                Icon(Icons.terminal_rounded, size: isLandscape ? 16 : 18, color: colors.chromeActive),
                SizedBox(width: isLandscape ? 6 : 8),
                Expanded(
                  child: TextField(
                    controller: kb.inputController,
                    focusNode: kb.focusNode,
                    autofocus: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.send,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: isLandscape ? 12 : 13.5,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Escribir comando o texto en Linux...',
                      hintStyle: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: isLandscape ? 11 : 12.5,
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: isLandscape ? 5 : 8,
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.07),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: colors.chromeActive),
                      ),
                    ),
                    onChanged: (t) => kb.onInput(client, t),
                    onSubmitted: (t) => kb.onSubmit(client, t),
                  ),
                ),
                const SizedBox(width: 4),
                _barButton(
                  label: 'Pegar portapapeles a Linux',
                  icon: Icons.content_paste_rounded,
                  color: colors.chromeActive,
                  size: isLandscape ? 16 : 18,
                  onPressed: () => kb.pasteClipboardToLinux(client),
                ),
                _barButton(
                  label: 'Enviar Enter',
                  icon: Icons.send_rounded,
                  color: colors.chromeActive,
                  size: isLandscape ? 16 : 18,
                  onPressed: () => kb.onSubmit(client, kb.inputController.text),
                ),
                _barButton(
                  label: 'Ocultar teclado',
                  icon: Icons.keyboard_hide_rounded,
                  color: Colors.white70,
                  size: isLandscape ? 18 : 20,
                  onPressed: onHideKeyboard,
                ),
              ],
            ),
          ),
          DesktopExtraKeysBar(
            colors: colors,
            compact: isLandscape,
            ctrlSticky: kb.ctrlSticky,
            altSticky: kb.altSticky,
            shiftSticky: kb.shiftSticky,
            superSticky: kb.superSticky,
            onToggleCtrl: onToggleCtrl,
            onToggleAlt: onToggleAlt,
            onToggleShift: onToggleShift,
            onToggleSuper: onToggleSuper,
            onQuickKey: (k) => kb.sendQuickKey(client, k),
            onCombo: (keys) => kb.sendCombo(client, keys),
          ),
        ],
      ),
    );
  }

  Widget _barButton({
    required String label,
    required IconData icon,
    required Color color,
    required double size,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      label: label,
      button: true,
      child: IconButton(
        icon: Icon(icon, size: size),
        color: color,
        constraints: isLandscape ? const BoxConstraints(minWidth: 28, minHeight: 28) : null,
        padding: isLandscape ? const EdgeInsets.all(4) : const EdgeInsets.all(8),
        onPressed: onPressed,
      ),
    );
  }
}
