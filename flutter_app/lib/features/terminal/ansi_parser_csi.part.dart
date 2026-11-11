part of 'ansi_parser.dart';

/// Despacha secuencias CSI (Control Sequence Introducer) sobre [TermScreen],
/// incluyendo posicionamiento absoluto horizontal/vertical (CHA/VPA/CNL/CPL)
/// requerido por interfaces TUI modernas como Antigravity CLI (BubbleTea).
extension _AnsiParserCsi on AnsiParser {
  void _dispatch(int cmd, String raw) {
    final private = raw.startsWith('?');
    final p = _parseParams(raw);
    switch (cmd) {
      case 0x41: // CUU: Cursor Up
        screen.moveRow(-_at(p, 0));
        break;
      case 0x42: // CUD: Cursor Down
        screen.moveRow(_at(p, 0));
        break;
      case 0x43: // CUF: Cursor Forward
        screen.moveCol(_at(p, 0));
        break;
      case 0x44: // CUB: Cursor Back
        screen.moveCol(-_at(p, 0));
        break;
      case 0x45: // CNL: Cursor Next Line (baja N filas y vuelve a columna 0)
        screen.moveRow(_at(p, 0));
        screen.carriageReturn();
        break;
      case 0x46: // CPL: Cursor Previous Line (sube N filas y vuelve a col 0)
        screen.moveRow(-_at(p, 0));
        screen.carriageReturn();
        break;
      case 0x47: // CHA: Cursor Horizontal Absolute (1-based)
      case 0x60: // HPA: Horizontal Position Absolute (1-based)
        screen.setCursor(screen.cursorRow, _at(p, 0) - 1);
        break;
      case 0x48: // CUP: Cursor Position
      case 0x66: // HVP: Horizontal and Vertical Position
        _place(p);
        break;
      case 0x64: // VPA: Vertical Line Position Absolute (1-based)
        screen.setCursor(_at(p, 0) - 1, screen.cursorCol);
        break;
      case 0x4a: // ED: Erase in Display
        final m = p.isEmpty ? 0 : (p[0] % 3);
        if (m == 2) {
          screen.clearAll();
        } else if (m == 1) {
          screen.clearAbove();
        } else {
          screen.clearBelow();
        }
        break;
      case 0x4b: // EL: Erase in Line
        screen.clearLine(p.isEmpty ? 0 : (p[0] % 4));
        break;
      case 0x6d: // SGR: Select Graphic Rendition
        _sgr(p);
        break;
      case 0x40: // ICH: Insert Characters
        screen.insertChars(_at(p, 0));
        break;
      case 0x50: // DCH: Delete Characters
        screen.deleteChars(_at(p, 0));
        break;
      case 0x58: // ECH: Erase Characters
        screen.eraseChars(_at(p, 0));
        break;
      case 0x4c: // IL: Insert Lines
        screen.insertLines(_at(p, 0));
        break;
      case 0x4d: // DL: Delete Lines
        screen.deleteLines(_at(p, 0));
        break;
      case 0x53: // SU: Scroll Up
        final n = _at(p, 0);
        for (var i = 0; i < n; i++) {
          screen.scrollUp();
        }
        break;
      case 0x54: // SD: Scroll Down
        final n = _at(p, 0);
        for (var i = 0; i < n; i++) {
          screen.scrollDown();
        }
        break;
      case 0x68: // SM / DECSET
      case 0x6c: // RM / DECRST
        _decMode(cmd == 0x68, private: private, p: p);
        break;
      case 0x72: // DECSTBM: margen de scroll (vim/tmux)
        if (p.isEmpty || (p.length == 1 && p[0] == 0)) {
          screen.resetScrollRegion();
        } else {
          final top = _at(p, 0);
          final bottom = p.length > 1 && p[1] > 0 ? p[1] : screen.rows;
          screen.setScrollRegion(top, bottom);
        }
        break;
      case 0x73: // SCOSC: Save Cursor
        if (!private) screen.saveCursor();
        break;
      case 0x75: // SCORC: Restore Cursor
        if (!private) screen.restoreCursor();
        break;
      case 0x63: // DA: reportar atributos del dispositivo
        onResponse?.call('\x1b[?1;2c');
        break;
      case 0x6e: // DSR: reportar posición del cursor (solo 6n)
        if (_at(p, 0) == 6) {
          onResponse?.call(
            '\x1b[${screen.cursorRow + 1};${screen.cursorCol + 1}R',
          );
        }
        break;
      default:
        break;
    }
  }

  void _place(List<int> p) {
    if (p.isEmpty || (p.length == 1 && p[0] == 0)) {
      screen.setCursor(0, 0);
      return;
    }
    final r = _at(p, 0) - 1;
    final c = (p.length > 1 && p[1] > 0) ? p[1] - 1 : 0;
    screen.setCursor(r, c);
  }

  void _decMode(bool set, {required bool private, required List<int> p}) {
    if (!private || p.isEmpty) return;
    switch (p[0]) {
      case 1049:
      case 1047:
      case 47:
        if (set) {
          screen.enterAlt();
        } else {
          screen.leaveAlt();
        }
        break;
      case 25:
        screen.setCursorVisible(set);
        break;
      case 1000:
      case 1002:
      case 1003:
        screen.mouseEnabled = set;
        break;
      case 2004:
        screen.bracketedPasteMode = set;
        break;
      case 1004:
        screen.focusEventsMode = set;
        break;
      default:
        break;
    }
  }

  List<int> _parseParams(String s) {
    if (s.isEmpty) return const [0];
    final out = <int>[];
    for (final part in s.split(';')) {
      final clean = part.replaceAll('?', '');
      final m =
          AnsiParser._numEnd.firstMatch(clean) ??
          AnsiParser._numAny.firstMatch(clean);
      out.add(m == null ? 0 : (int.tryParse(m.group(0)!) ?? 0));
    }
    return out;
  }

  int _at(List<int> p, int i) => (i < p.length && p[i] > 0) ? p[i] : 1;
}
