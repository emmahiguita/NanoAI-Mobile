import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

/// Controlador de teclado virtual, modificadores sticky X11 y portapapeles.
///
/// Traduce eventos IME de Android (incluyendo difs de composición y pegado)
/// a keysyms X11 y sincroniza bloques largos mediante `ClientCutText`.
class VncKeyboardController {
  final FocusNode focusNode = FocusNode();
  final TextEditingController inputController = TextEditingController();

  bool ctrlSticky = false;
  bool altSticky = false;
  bool shiftSticky = false;
  bool superSticky = false;

  String _lastKeyboardText = '';
  bool _keyboardClearing = false;

  void dispose() {
    focusNode.dispose();
    inputController.dispose();
  }

  void sendQuickKey(VncClient? client, int keysym) {
    client?.sendKeyEvent(keysym, true);
    client?.sendKeyEvent(keysym, false);
  }

  void typeString(VncClient? client, String text) {
    if (client == null) return;
    for (final char in text.codeUnits) {
      if (char == 0x0A || char == 0x0D) {
        client.sendKeyEvent(0xFF0D, true);
        client.sendKeyEvent(0xFF0D, false);
      } else {
        final keysym = x11Keysym(char);
        client.sendKeyEvent(keysym, true);
        client.sendKeyEvent(keysym, false);
      }
    }
  }

  void sendCombo(VncClient? client, List<int> keys) {
    for (final k in keys) {
      client?.sendKeyEvent(k, true);
    }
    for (final k in keys.reversed) {
      client?.sendKeyEvent(k, false);
    }
    HapticFeedback.selectionClick();
  }

  void clearBuffer() {
    _keyboardClearing = true;
    inputController.clear();
    _lastKeyboardText = '';
    _keyboardClearing = false;
  }

  Future<void> pasteClipboardToLinux(VncClient? client) async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text;
    if (text == null || text.isEmpty || client == null) return;

    client.sendClientCutText(text);
    if (text.length <= 160 && !text.contains('\n')) {
      typeString(client, text);
    } else {
      client.sendKeyEvent(0xFFE1, true);
      client.sendKeyEvent(0xFF63, true);
      client.sendKeyEvent(0xFF63, false);
      client.sendKeyEvent(0xFFE1, false);
    }
    HapticFeedback.lightImpact();
  }

  void onSubmit(VncClient? client, String text) {
    if (client == null) return;
    if (text.isNotEmpty && text != _lastKeyboardText) {
      if (text.startsWith(_lastKeyboardText)) {
        typeString(client, text.substring(_lastKeyboardText.length));
      } else {
        typeString(client, text);
      }
    }
    client.sendKeyEvent(0xFF0D, true);
    client.sendKeyEvent(0xFF0D, false);
    clearBuffer();
  }

  void onInput(VncClient? client, String text) {
    if (_keyboardClearing || client == null) return;
    if (text.length > 80 || text.contains('\n')) {
      client.sendClientCutText(text);
    }

    final prevUnits = _lastKeyboardText.codeUnits;
    final newUnits = text.codeUnits;
    int common = 0;
    while (common < prevUnits.length &&
        common < newUnits.length &&
        prevUnits[common] == newUnits[common]) {
      common++;
    }
    for (var d = common; d < prevUnits.length; d++) {
      client.sendKeyEvent(0xFF08, true);
      client.sendKeyEvent(0xFF08, false);
    }
    for (var i = common; i < newUnits.length; i++) {
      final char = newUnits[i];
      if (char >= 0xD800 && char <= 0xDFFF) continue;
      final keysym = x11Keysym(char);
      client.sendKeyEvent(keysym, true);
      client.sendKeyEvent(keysym, false);
    }
    _lastKeyboardText = text;
  }

  int x11Keysym(int codeUnit) {
    switch (codeUnit) {
      case 0x08:
        return 0xFF08;
      case 0x09:
        return 0xFF09;
      case 0x0A:
      case 0x0D:
        return 0xFF0D;
      case 0x1B:
        return 0xFF1B;
      case 0x7F:
        return 0xFFFF;
    }
    if (codeUnit >= 0x20 && codeUnit <= 0x7E) return codeUnit;
    if (codeUnit >= 0xA0 && codeUnit <= 0xFF) return codeUnit;
    return 0x01000000 + codeUnit;
  }
}
