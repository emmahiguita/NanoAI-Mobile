import 'dart:convert';

import 'term_screen.dart';

part 'ansi_parser_csi.part.dart';
part 'ansi_parser_sgr.part.dart';

/// Máquina de estados ANSI/VT100: convierte bytes del PTY en operaciones
/// sobre [TermScreen]. Separa la decodificación CSI y SGR en partes modulares.
class AnsiParser {
  final TermScreen screen;
  int _state = 0; // 0 texto, 1 esc, 2 csi, 3 osc, 4 charset
  final StringBuffer _csi = StringBuffer();
  final StringBuffer _osc = StringBuffer();
  void Function(String title)? onTitle; // OSC 0/2 callback

  /// Se invoca cuando el modo ?1004 está activo y el terminal gana o pierde foco.
  void Function({required bool focused})? onFocusChange;

  /// Respuestas a consultas del programa (DA \x1b[c, DSR \x1b[6n).
  void Function(String data)? onResponse;

  /// OSC 52 (portapapeles): texto decodificado desde Base64.
  void Function(String text)? onClipboard;

  /// OSC 7 (cwd): directorio actual reportado por el shell.
  void Function(String cwd)? onCwd;

  /// Expresiones regulares precompiladas para parámetros numéricos CSI.
  static final RegExp _numEnd = RegExp(r'[0-9]+\z');
  static final RegExp _numAny = RegExp(r'[0-9]+');

  AnsiParser(this.screen);

  void reset() {
    _state = 0;
    _csi.clear();
    _osc.clear();
  }

  void consume(int ch) {
    switch (_state) {
      case 0:
        _text(ch);
        return;
      case 1:
        _esc(ch);
        return;
      case 2:
        _csiState(ch);
        return;
      case 3:
        if (ch == 0x07 || ch == 0x1b) {
          _handleOsc(_osc.toString());
          _osc.clear();
          _state = (ch == 0x1b) ? 1 : 0;
        } else if (ch >= 0x20 && _osc.length < 4096) {
          _osc.writeCharCode(ch);
        }
        return;
      default:
        _state = 0;
        return;
    }
  }

  void _text(int ch) {
    switch (ch) {
      case 0x1b:
        _state = 1;
        return;
      case 0x0d:
        screen.carriageReturn();
        return;
      case 0x0a:
      case 0x0b:
      case 0x0c:
        screen.newline();
        return;
      case 0x08:
      case 0x7f:
        screen.backspace();
        return;
      case 0x09:
        screen.tab();
        return;
      case 0x07:
        return;
      default:
        if (ch >= 0x20) screen.put(ch);
    }
  }

  void _esc(int ch) {
    _state = 0;
    switch (ch) {
      case 0x5b:
        _state = 2;
        _csi.clear();
        return;
      case 0x5d:
        _state = 3;
        return;
      case 0x28:
      case 0x29:
      case 0x2a:
      case 0x2b:
        _state = 4;
        return;
      case 0x37:
        screen.saveCursor();
        return;
      case 0x38:
        screen.restoreCursor();
        return;
      case 0x63:
        screen.clearAll();
        return;
      case 0x4d:
        screen.scrollDown();
        return;
      case 0x45:
        screen.carriageReturn();
        screen.newline();
        return;
      case 0x41:
        screen.moveRow(-1);
        return;
      case 0x42:
        screen.moveRow(1);
        return;
      case 0x43:
        screen.moveCol(1);
        return;
      case 0x44:
        screen.moveCol(-1);
        return;
      default:
        return;
    }
  }

  void _handleOsc(String osc) {
    final semi = osc.indexOf(';');
    if (semi < 0) return;
    final ps = int.tryParse(osc.substring(0, semi)) ?? -1;
    final pt = osc.substring(semi + 1);
    if ((ps == 0 || ps == 2) && pt.isNotEmpty) {
      onTitle?.call(pt);
    } else if (ps == 8) {
      final semi2 = pt.indexOf(';');
      final url = semi2 >= 0 ? pt.substring(semi2 + 1) : pt;
      screen.setLink(url.isEmpty ? null : url);
    } else if (ps == 7) {
      final uri = pt.startsWith('file://')
          ? pt.substring('file://'.length)
          : pt;
      final slash = uri.indexOf('/');
      final path = slash >= 0 ? uri.substring(slash) : uri;
      if (path.isNotEmpty) {
        try {
          onCwd?.call(Uri.decodeComponent(path));
        } catch (_) {
          onCwd?.call(path);
        }
      }
    } else if (ps == 52) {
      final semi2 = pt.indexOf(';');
      if (semi2 >= 0) {
        final selector = pt.substring(0, semi2);
        final b64 = pt.substring(semi2 + 1);
        if (selector == 'c' && b64.isNotEmpty) {
          try {
            onClipboard?.call(utf8.decode(base64.decode(b64)));
          } catch (_) {}
        }
      }
    }
  }

  void _csiState(int ch) {
    if (ch >= 0x40 && ch <= 0x7e) {
      _state = 0;
      _dispatch(ch, _csi.toString());
    } else if (_csi.length < 1024) {
      _csi.writeCharCode(ch);
    } else {
      _state = 0;
      _csi.clear();
    }
  }
}
