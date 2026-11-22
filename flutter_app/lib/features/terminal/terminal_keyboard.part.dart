part of 'terminal_core.dart';

/// Componente keyboard: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalKeyboard on _TerminalStateBase {
  /// Handler global de teclado (HardwareKeyboard). En modo PTY interactivo cada
  /// keydown se convierte a bytes y se envía al terminal (vim/htop/agy necesitan
  /// teclas individuales y secuencias Shift+flecha). Fuera de PTY conserva Ctrl+L/C.
  @override
  bool _onKey(KeyEvent e) {
    // Ninguna tecla de otra pantalla o pestaña se envía a este PTY.
    if (!_alive || !mounted || !_ptyVisible || !_fn.hasFocus) {
      _ctrl = false;
      return false;
    }
    if (e is! KeyDownEvent) {
      if (e is KeyUpEvent &&
          (e.logicalKey == LogicalKeyboardKey.controlLeft ||
              e.logicalKey == LogicalKeyboardKey.controlRight)) {
        _ctrl = false;
      }
      return false;
    }
    if (e.logicalKey == LogicalKeyboardKey.controlLeft ||
        e.logicalKey == LogicalKeyboardKey.controlRight) {
      _ctrl = true;
      return false;
    }
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isArrow =
        e.logicalKey == LogicalKeyboardKey.arrowUp ||
        e.logicalKey == LogicalKeyboardKey.arrowDown ||
        e.logicalKey == LogicalKeyboardKey.arrowLeft ||
        e.logicalKey == LogicalKeyboardKey.arrowRight;
    // El editor conserva caracteres, mayúsculas y composición IME. El modo directo
    // o Shift+flecha se envían directo al PTY para programas TUI interactivos.
    if (_ptyActive &&
        !widget.directInput &&
        !_ctrl &&
        !(isShift && isArrow) &&
        !HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    if (_ptyActive) {
      if (_ctrl) {
        if (e.logicalKey == LogicalKeyboardKey.keyC) {
          _ctrl = false;
          _pty!.writeBytes([0x03]);
          return true;
        }
        if (e.logicalKey == LogicalKeyboardKey.keyL) {
          _ctrl = false;
          _pty!.write('\x0c');
          return true;
        }
        if (e.logicalKey == LogicalKeyboardKey.keyZ) {
          _ctrl = false;
          _pty!.write('\x1a');
          return true;
        }
        if (e.logicalKey == LogicalKeyboardKey.keyD) {
          _ctrl = false;
          _pty!.write('\x04');
          return true;
        }
        final ch = const KeyboardMapper().logicalToChar(e.logicalKey);
        if (ch != null && ch >= 0x61 && ch <= 0x7a) {
          _pty!.writeBytes([ch - 0x60]);
          return true;
        }
        if (ch != null && ch >= 0x41 && ch <= 0x5a) {
          _pty!.writeBytes([ch - 0x40]);
          return true;
        }
        return false;
      }
      if (HardwareKeyboard.instance.isAltPressed &&
          !HardwareKeyboard.instance.isControlPressed) {
        final bytes = const KeyboardMapper().keyToPtyBytes(
          e.logicalKey,
          ctrl: _ctrl,
          shift: isShift,
        );
        if (bytes != null && bytes.length == 1 && bytes[0] >= 0x20) {
          _pty!.writeBytes([0x1b, bytes[0]]);
          return true;
        }
      }
      if (e.logicalKey == LogicalKeyboardKey.enter ||
          e.logicalKey == LogicalKeyboardKey.numpadEnter) {
        submitEditorLine(_in.text);
        return true;
      }
      final bytes = const KeyboardMapper().keyToPtyBytes(
        e.logicalKey,
        ctrl: _ctrl,
        shift: isShift,
      );
      if (bytes != null) _pty!.writeBytes(bytes);
      return bytes != null;
    }
    if (_ctrl && e.logicalKey == LogicalKeyboardKey.keyL) {
      _controller.clear();
      _ctrl = false;
      return true;
    }
    if (_ctrl && e.logicalKey == LogicalKeyboardKey.keyC) {
      _out('^C', Ln.stdout);
      _in.clear();
      _ctrl = false;
      return true;
    }
    return false;
  }
}
