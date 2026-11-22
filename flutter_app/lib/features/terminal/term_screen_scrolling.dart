part of 'term_screen.dart';

/// Desplazamiento vertical del grid y región DECSTBM con reciclaje de filas.
extension TermScreenScrolling on TermScreen {
  /// Desplaza una línea hacia arriba enviando la superior al scrollback principal.
  void scrollUp() {
    final topRow = _cellList[0];
    List<TermCell>? recycledRow;

    if (_alt == null) {
      _history.add(topRow);
      if (_history.length > TermScreen.maxHistory) {
        recycledRow = _history.removeFirst();
        for (final cell in recycledRow) {
          cell.reset();
        }
      }
    } else {
      recycledRow = topRow;
      for (final cell in recycledRow) {
        cell.reset();
      }
    }

    for (var r = 0; r < rows - 1; r++) {
      _cellList[r] = _cellList[r + 1];
    }
    _cellList[rows - 1] = recycledRow ?? _blankRow();
    if (_row > 0) _row--;
  }

  /// Desplaza el grid una línea hacia abajo limpiando la fila superior.
  void scrollDown() {
    final bottomRow = _cellList[rows - 1];
    for (var r = rows - 1; r > 0; r--) {
      _cellList[r] = _cellList[r - 1];
    }
    for (final cell in bottomRow) {
      cell.reset();
    }
    _cellList[0] = bottomRow;
  }

  /// Scroll hacia arriba solo dentro del margen [_scrollTop, _scrollBottom] (DECSTBM).
  void scrollUpRegion() {
    final top = _scrollTop;
    final bottom = _scrollBottom;
    if (top >= bottom) return;
    final topRow = _cellList[top];
    for (var r = top; r < bottom; r++) {
      _cellList[r] = _cellList[r + 1];
    }
    for (final cell in topRow) {
      cell.reset();
    }
    _cellList[bottom] = topRow;
  }

  /// Entra al buffer alterno (vim/tmux) preservando la posición del cursor principal.
  void enterAlt() {
    if (_alt != null) return;
    _saveMainR = _row;
    _saveMainC = _col;
    _alt = List.generate(rows, (_) => _blankRow());
    _row = _saveAltR.clamp(0, rows - 1);
    _col = _saveAltC.clamp(0, cols - 1);
    resetScrollRegion();
  }

  /// Sale del buffer alterno restaurando el cursor principal.
  void leaveAlt() {
    if (_alt == null) return;
    _saveAltR = _row;
    _saveAltC = _col;
    _alt = null;
    _row = _saveMainR.clamp(0, rows - 1);
    _col = _saveMainC.clamp(0, cols - 1);
  }

  /// Establece el margen de scroll 1-indexado [top, bottom] (DECSTBM).
  void setScrollRegion(int top, int bottom) {
    if (top == 0 && bottom == 0) {
      resetScrollRegion();
      return;
    }
    var t = (top - 1).clamp(0, rows - 1);
    var b = (bottom - 1).clamp(0, rows - 1);
    if (t >= b) {
      t = 0;
      b = 0;
    }
    _scrollTop = t;
    _scrollBottom = b;
    _row = _row.clamp(0, rows - 1);
    _col = 0;
  }

  /// Restablece el margen de scroll a pantalla completa.
  void resetScrollRegion() {
    _scrollTop = 0;
    _scrollBottom = 0;
  }

  /// Indica si hay un margen DECSTBM activo distinto de la pantalla completa.
  bool get hasScrollRegion => _scrollBottom > _scrollTop;
}
