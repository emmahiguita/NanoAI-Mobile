import 'dart:collection';
import 'dart:math' as math;

import 'term_cell.dart';
import 'term_sgr_state.dart';

export 'term_cell.dart' show TermCell;

part 'term_screen_editing.dart';
part 'term_screen_scrolling.dart';
part 'term_screen_sgr.dart';

/// Buffer de pantalla del terminal: grid de [TermCell], cursor, scrollback y modos.
///
/// SRP: mantiene el estado del viewport principal/alterno y delega atributos
/// SGR en [TermSgrState] y edición/scroll en [TermScreenEditing].
class TermScreen {
  int rows;
  int cols;
  late List<List<TermCell>> _main;
  List<List<TermCell>>? _alt;

  /// Scrollback en buffer circular O(1) para evitar desplazamientos O(N) al podar.
  final ListQueue<List<TermCell>> _history = ListQueue<List<TermCell>>();
  static const int maxHistory = 2000;

  int _row = 0;
  int _col = 0;
  int _saveMainR = 0, _saveMainC = 0;
  int _saveAltR = 0, _saveAltC = 0;
  int _saveR = 0, _saveC = 0;
  final TermSgrState _sgr = TermSgrState();
  bool _cursorVisible = true; // DECSET/DECRST 25
  bool mouseEnabled = false; // DECSET/DECRST 1000
  int _scrollTop = 0;
  int _scrollBottom = 0; // 0 = sin margen (pantalla completa)

  /// True cuando el programa remoto activó bracketed paste (DECSET ?2004).
  bool bracketedPasteMode = false;

  /// True cuando el programa remoto activó reporte de foco (?1004).
  bool focusEventsMode = false;

  TermScreen({this.rows = 24, this.cols = 80}) {
    _main = List.generate(rows, (_) => _blankRow());
  }

  List<TermCell> _blankRow() => List.generate(cols, (_) => TermCell());
  List<List<TermCell>> get _cellList => _alt ?? _main;

  TermCell getCell(int r, int c) => _cellList[r][c];
  /// Devuelve la fila viva del buffer sin clonar la lista en cada frame.
  List<TermCell> rowView(int r) => _cellList[r];
  int get cursorRow => _row;
  int get cursorCol => _col;
  bool get inAltScreen => _alt != null;
  bool get cursorVisible => _cursorVisible;
  void setCursorVisible(bool v) => _cursorVisible = v;

  /// Acceso indexado al historial de scrollback (arriba del viewport).
  List<TermCell> historyRow(int i) => _history.elementAt(i);
  int get historyLength => _history.length;
  void clearHistory() => _history.clear();

  /// Redimensiona los buffers principal y alterno de forma independiente.
  void resize(int r, int c) {
    rows = r.clamp(1, 200);
    cols = c.clamp(1, 300);
    _main = _resizeBuffer(_main, rows, cols);
    if (_alt != null) _alt = _resizeBuffer(_alt!, rows, cols);
    _row = _row.clamp(0, rows - 1);
    _col = _col.clamp(0, cols - 1);
    resetScrollRegion();
  }

  List<List<TermCell>> _resizeBuffer(List<List<TermCell>> buf, int r, int c) {
    final next = List.generate(r, (_) => _blankRow());
    for (var rr = 0; rr < r && rr < buf.length; rr++) {
      for (var cc = 0; cc < c && cc < buf[rr].length; cc++) {
        next[rr][cc] = buf[rr][cc];
      }
    }
    return next;
  }

  /// Escribe un codepoint en la posición actual manejando caracteres doble ancho.
  void put(int ch) {
    if (_row >= rows || _col >= cols) return;
    final wide = isWideTerminalChar(ch);
    if (wide && _col >= cols - 1) {
      _col = 0;
      newline();
      if (_row >= rows) return;
    }
    _sgr.applyToCell(_cellList[_row][_col], ch, wide: wide);
    _col++;
    if (wide && _col < cols) {
      _sgr.applyContinuationToCell(_cellList[_row][_col]);
      _col++;
    }
    if (_col >= cols) {
      _col = 0;
      newline();
    }
  }

  /// Avanza una línea respetando el margen DECSTBM si está activo.
  void newline() {
    if (hasScrollRegion) {
      if (_row >= _scrollBottom) {
        scrollUpRegion();
      } else {
        _row++;
      }
    } else if (_row + 1 >= rows) {
      scrollUp();
    } else {
      _row++;
    }
  }

  void carriageReturn() => _col = 0;

  void backspace() {
    if (_col <= 0) return;
    _col--;
    _snapFromContinuation();
  }

  void tab() => _col = math.min(cols - 1, ((_col ~/ 8) + 1) * 8);
  void indexLineLF() => newline();
  void moveRow(int d) => _row = (_row + d).clamp(0, rows - 1);

  void moveCol(int d) {
    _col = (_col + d).clamp(0, cols - 1);
    _snapFromContinuation();
  }

  void _snapFromContinuation() {
    if (_col > 0 && _col < cols) {
      final c = _cellList[_row][_col];
      final prev = _cellList[_row][_col - 1];
      if (c.ch == 0 && !c.wide && prev.wide) _col--;
    }
  }

  void setCursor(int r, int c) {
    _row = r.clamp(0, rows - 1);
    _col = c.clamp(0, cols - 1);
    _snapFromContinuation();
  }

  void saveCursor() {
    _saveR = _row;
    _saveC = _col;
  }

  void restoreCursor() {
    _row = _saveR;
    _col = _saveC;
    _snapFromContinuation();
  }
}
