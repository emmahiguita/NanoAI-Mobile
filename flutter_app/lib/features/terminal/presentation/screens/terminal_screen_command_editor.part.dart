part of 'terminal_screen.dart';

/// Lógica de edición, navegación de historial (↑/↓) y manipulación de comandos CLI.
extension _TerminalCommandEditor on _TerminalTabScreenState {
  /// Envía la línea a la pestaña activa, guarda en historial (máx 500) y limpia el estado.
  void _submitTerminalCommand(String text) {
    final clean = text.trim();
    if (clean.isNotEmpty) {
      if (_history.isEmpty || _history.last != clean) {
        _history.add(clean);
        if (_history.length > 500) _history.removeAt(0);
      }
      _historyIndex = _history.length;
      _savedDraft = '';
    }
    _activeTerminalState?.submitEditorLine(text);
  }

  void _navigateHistoryPrev() {
    if (_history.isEmpty) return;
    if (_historyIndex == _history.length || _historyIndex == -1) {
      _savedDraft = _commandController.text;
      _historyIndex = _history.length - 1;
    } else if (_historyIndex > 0) {
      _historyIndex--;
    }
    final cmd = _history[_historyIndex];
    _commandController.value = TextEditingValue(
      text: cmd,
      selection: TextSelection.collapsed(offset: cmd.length),
    );
  }

  void _navigateHistoryNext() {
    if (_history.isEmpty || _historyIndex == -1) return;
    if (_historyIndex < _history.length - 1) {
      _historyIndex++;
      final cmd = _history[_historyIndex];
      _commandController.value = TextEditingValue(
        text: cmd,
        selection: TextSelection.collapsed(offset: cmd.length),
      );
    } else {
      _historyIndex = _history.length;
      _commandController.value = TextEditingValue(
        text: _savedDraft,
        selection: TextSelection.collapsed(offset: _savedDraft.length),
      );
    }
  }

  /// Borra la selección activa o el carácter anterior de forma segura aunque no haya foco.
  void _deleteChar() {
    final val = _commandController.value;
    if (val.text.isEmpty) return;
    if (!val.selection.isValid) {
      final next = val.text.substring(0, val.text.length - 1);
      _commandController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
      return;
    }
    if (val.selection.isCollapsed) {
      final offset = val.selection.baseOffset;
      if (offset > 0) {
        final newText =
            val.text.substring(0, offset - 1) + val.text.substring(offset);
        _commandController.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: offset - 1),
        );
      }
    } else {
      final start = val.selection.start;
      final end = val.selection.end;
      final newText = val.text.substring(0, start) + val.text.substring(end);
      _commandController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: start),
      );
    }
  }

  /// Desplaza el cursor horizontalmente usando el final del texto si el campo está sin foco.
  void _moveCursor(int delta) {
    final val = _commandController.value;
    final current = val.selection.isValid
        ? val.selection.baseOffset
        : val.text.length;
    final target = (current + delta).clamp(0, val.text.length);
    _commandController.selection = TextSelection.collapsed(offset: target);
  }

  /// Interrumpe el proceso activo enviando `0x03` (SIGINT/ETX) sin añadir `\r`.
  void _interruptCommand() {
    _commandController.clear();
    _activeTerminalState?.sendInterrupt();
  }

  void _insertSnippet(String snippet) {
    final val = _commandController.value;
    final start =
        val.selection.start >= 0 ? val.selection.start : val.text.length;
    final end = val.selection.end >= 0 ? val.selection.end : val.text.length;
    final prefix = val.text.substring(0, start);
    final suffix = val.text.substring(end);
    final newText = '$prefix$snippet$suffix';
    final newOffset = start + snippet.length;
    _commandController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }
}
