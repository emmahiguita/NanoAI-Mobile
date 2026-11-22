part of 'term_screen.dart';

/// Operaciones de borrado, inserción y desplazamiento sobre el grid activo.
///
/// Se mantiene como `part` para encapsular el estado interno de [TermScreen]
/// sin exponer sus buffers mutables y mantener cada archivo bajo 200 líneas.
extension TermScreenEditing on TermScreen {
  /// Limpia toda la pantalla activa, reinicia el cursor y borra el scrollback.
  void clearAll() {
    for (final line in _cellList) {
      for (final cell in line) {
        cell.reset();
      }
    }
    _row = 0;
    _col = 0;
    clearHistory();
    resetScrollRegion();
  }

  /// Borra desde el cursor hasta el final de la pantalla (CSI 0 J).
  void clearBelow() {
    for (var c = _col; c < cols; c++) {
      _cellList[_row][c].reset();
    }
    for (var r = _row + 1; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        _cellList[r][c].reset();
      }
    }
  }

  /// Borra desde el inicio de la pantalla hasta el cursor inclusive (CSI 1 J).
  void clearAbove() {
    for (var r = 0; r < _row; r++) {
      for (var c = 0; c < cols; c++) {
        _cellList[r][c].reset();
      }
    }
    for (var c = 0; c <= _col && c < cols; c++) {
      _cellList[_row][c].reset();
    }
  }

  /// Borra parcial o totalmente la línea actual según [mode] (0, 1 o 2).
  void clearLine(int mode) {
    if (_row >= rows) return;
    final line = _cellList[_row];
    if (mode == 0) {
      for (var c = _col; c < cols; c++) {
        line[c].reset();
      }
    } else if (mode == 1) {
      for (var c = 0; c <= _col && c < cols; c++) {
        line[c].reset();
      }
    } else {
      for (var c = 0; c < cols; c++) {
        line[c].reset();
      }
    }
  }

  /// Inserta [n] celdas en blanco en el cursor reutilizando celdas existentes.
  void insertChars(int n) {
    final m = math.min(n, cols - _col);
    if (m <= 0) return;
    final line = _cellList[_row];
    final recycled = <TermCell>[
      for (var c = cols - m; c < cols; c++) line[c]..reset(),
    ];
    for (var c = cols - 1; c >= _col + m; c--) {
      line[c] = line[c - m];
    }
    for (var i = 0; i < m; i++) {
      line[_col + i] = recycled[i];
    }
  }

  /// Elimina [n] celdas desde el cursor y rellena a la derecha reutilizando celdas.
  void deleteChars(int n) {
    final m = math.min(n, cols - _col);
    if (m <= 0) return;
    final line = _cellList[_row];
    final recycled = <TermCell>[
      for (var c = _col; c < _col + m; c++) line[c]..reset(),
    ];
    for (var c = _col; c < cols - m; c++) {
      line[c] = line[c + m];
    }
    for (var i = 0; i < m; i++) {
      line[cols - m + i] = recycled[i];
    }
  }

  /// Borra [n] caracteres desde el cursor sin desplazar el resto de la línea.
  void eraseChars(int n) {
    final m = math.min(n, cols - _col);
    if (m <= 0) return;
    for (var c = _col; c < _col + m; c++) {
      _cellList[_row][c].reset();
    }
  }

  /// Inserta [n] líneas en blanco en la fila del cursor reciclando las inferiores.
  void insertLines(int n) {
    final m = math.min(n, rows - _row);
    if (m <= 0) return;
    final recycled = <List<TermCell>>[];
    for (var rr = rows - 1; rr >= rows - m; rr--) {
      recycled.add(_cellList[rr]);
    }
    for (final row in recycled) {
      for (final cell in row) {
        cell.reset();
      }
    }
    for (var rr = rows - 1; rr >= _row + m; rr--) {
      _cellList[rr] = _cellList[rr - m];
    }
    for (var i = 0; i < m; i++) {
      _cellList[_row + i] = recycled[i];
    }
  }

  /// Elimina [n] líneas desde la fila del cursor reciclando las eliminadas al final.
  void deleteLines(int n) {
    final m = math.min(n, rows - _row);
    if (m <= 0) return;
    final recycled = <List<TermCell>>[];
    for (var rr = _row; rr < _row + m; rr++) {
      recycled.add(_cellList[rr]);
    }
    for (final row in recycled) {
      for (final cell in row) {
        cell.reset();
      }
    }
    for (var rr = _row; rr < rows - m; rr++) {
      _cellList[rr] = _cellList[rr + m];
    }
    for (var i = 0; i < m; i++) {
      _cellList[rows - m + i] = recycled[i];
    }
  }
}
