/// Celda individual del buffer de terminal y clasificación de ancho Unicode.
///
/// Modelo puro sin dependencias de Flutter: solo estado de celda y copia
/// profunda mediante [clone] para evitar aliasing al desplazar filas.
library;

/// Celda individual del grid de terminal (carácter, colores, atributos SGR y link).
class TermCell {
  int ch = 0;
  int fg = 255;
  int bg = 256;
  bool bold = false;
  bool dim = false;
  bool reverse = false;
  bool italic = false; // SGR 3
  bool underline = false; // SGR 4
  bool blink = false; // SGR 5 (se almacena; sin animación aún)
  bool strikethrough = false; // SGR 9
  bool overline = false; // SGR 53
  int? fgRgb;
  int? bgRgb;
  bool wide = false; // carácter de doble ancho (CJK, emoji)
  String? linkUrl; // hipervínculo OSC 8 (null = sin link)

  /// Restablece la celda a valores neutros para reutilizarla sin asignar memoria.
  void reset() {
    ch = 0;
    fg = 255;
    bg = 256;
    bold = false;
    dim = false;
    reverse = false;
    italic = false;
    underline = false;
    blink = false;
    strikethrough = false;
    overline = false;
    fgRgb = null;
    bgRgb = null;
    wide = false;
    linkUrl = null;
  }

  /// Crea una copia independiente para evitar que filas recicladas compartan estado.
  TermCell clone() {
    return TermCell()
      ..ch = ch
      ..fg = fg
      ..bg = bg
      ..bold = bold
      ..dim = dim
      ..reverse = reverse
      ..italic = italic
      ..underline = underline
      ..blink = blink
      ..strikethrough = strikethrough
      ..overline = overline
      ..fgRgb = fgRgb
      ..bgRgb = bgRgb
      ..wide = wide
      ..linkUrl = linkUrl;
  }
}

/// Determina si un codepoint Unicode ocupa 2 columnas (East Asian Width / emoji).
bool isWideTerminalChar(int cp) {
  if (cp >= 0x4E00 && cp <= 0x9FFF) return true;
  if (cp >= 0x3400 && cp <= 0x4DBF) return true;
  if (cp >= 0x20000 && cp <= 0x2A6DF) return true;
  if (cp >= 0xF900 && cp <= 0xFAFF) return true;
  if (cp >= 0x2F800 && cp <= 0x2FA1F) return true;
  if (cp >= 0xFF01 && cp <= 0xFF60) return true;
  if (cp >= 0xFFE0 && cp <= 0xFFE6) return true;
  if (cp >= 0xAC00 && cp <= 0xD7AF) return true;
  if (cp >= 0x3040 && cp <= 0x309F) return false;
  if (cp >= 0x30A0 && cp <= 0x30FF) return true;
  if (cp >= 0x1F000 && cp <= 0x1FFFF) return true;
  if (cp >= 0x2600 && cp <= 0x27BF) return true;
  if (cp >= 0x2300 && cp <= 0x23FF) return true;
  if (cp >= 0x3000 && cp <= 0x303F) return true;
  return false;
}
