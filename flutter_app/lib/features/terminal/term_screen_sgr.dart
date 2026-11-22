part of 'term_screen.dart';

/// Métodos SGR y enlaces OSC 8 delegados desde [TermScreen] hacia [TermSgrState].
extension TermScreenSgr on TermScreen {
  void sgrReset() => _sgr.reset();
  void sgrFg(int v) => _sgr.fg = v;
  void sgrBg(int v) => _sgr.bg = v;

  void sgrFgRgb(int rgb) {
    _sgr.fgRgb = rgb;
    _sgr.fg = 255;
  }

  void sgrBgRgb(int rgb) {
    _sgr.bgRgb = rgb;
    _sgr.bg = 256;
  }

  void sgrBoldOn() {
    _sgr.bold = true;
    _sgr.dim = false;
  }

  void sgrDimOn() {
    _sgr.dim = true;
    _sgr.bold = false;
  }

  void sgrWeightOff() {
    _sgr.bold = false;
    _sgr.dim = false;
  }

  void sgrReverseOn() => _sgr.reverse = true;
  void sgrReverseOff() => _sgr.reverse = false;
  void sgrItalicOn() => _sgr.italic = true;
  void sgrItalicOff() => _sgr.italic = false;
  void sgrUnderlineOn() => _sgr.underline = true;
  void sgrUnderlineOff() => _sgr.underline = false;
  void sgrBlinkOn() => _sgr.blink = true;
  void sgrBlinkOff() => _sgr.blink = false;
  void sgrStrikeOn() => _sgr.strikethrough = true;
  void sgrStrikeOff() => _sgr.strikethrough = false;
  void sgrOverlineOn() => _sgr.overline = true;
  void sgrOverlineOff() => _sgr.overline = false;

  /// Asigna o limpia la URL OSC 8 activa para las siguientes celdas escritas.
  void setLink(String? url) => _sgr.linkUrl = url;
}
