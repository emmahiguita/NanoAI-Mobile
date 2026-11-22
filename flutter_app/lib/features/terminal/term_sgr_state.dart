/// Estado gráfico activo (SGR) y enlace OSC 8 que se estampan en cada celda.
library;

import 'term_cell.dart';

/// Mantiene los atributos de estilo actuales del cursor y los aplica al escribir.
///
/// Separa la responsabilidad de atributos SGR del grid de filas/scrollback.
class TermSgrState {
  int fg = 255;
  int bg = 256;
  int? fgRgb;
  int? bgRgb;
  bool bold = false;
  bool dim = false;
  bool reverse = false;
  bool italic = false;
  bool underline = false;
  bool blink = false;
  bool strikethrough = false;
  bool overline = false;
  String? linkUrl;

  /// Reinicia todos los atributos SGR a los valores por defecto (CSI 0 m).
  void reset() {
    fg = 255;
    bg = 256;
    fgRgb = null;
    bgRgb = null;
    bold = dim = reverse = false;
    italic = underline = blink = false;
    strikethrough = overline = false;
  }

  /// Aplica el estilo actual sobre la celda principal donde se escribe [ch].
  void applyToCell(TermCell cell, int ch, {required bool wide}) {
    cell.ch = ch;
    cell.fg = fg;
    cell.bg = bg;
    cell.fgRgb = fgRgb;
    cell.bgRgb = bgRgb;
    cell.bold = bold;
    cell.dim = dim;
    cell.reverse = reverse;
    cell.italic = italic;
    cell.underline = underline;
    cell.blink = blink;
    cell.strikethrough = strikethrough;
    cell.overline = overline;
    cell.wide = wide;
    cell.linkUrl = linkUrl;
  }

  /// Configura la segunda celda de un carácter doble ancho con el fondo activo.
  void applyContinuationToCell(TermCell cell) {
    cell.ch = 0;
    cell.fg = fg;
    cell.bg = bg;
    cell.fgRgb = fgRgb;
    cell.bgRgb = bgRgb;
    cell.bold = false;
    cell.dim = false;
    cell.reverse = false;
    cell.italic = false;
    cell.underline = false;
    cell.blink = false;
    cell.strikethrough = false;
    cell.overline = false;
    cell.wide = false;
    cell.linkUrl = linkUrl;
  }
}
