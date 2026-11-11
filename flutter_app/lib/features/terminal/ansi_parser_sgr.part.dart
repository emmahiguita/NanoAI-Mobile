part of 'ansi_parser.dart';

/// Interpreta atributos gráficos SGR (Select Graphic Rendition: colores ANSI,
/// paleta de 256 colores, TrueColor RGB y estilos de texto) sobre [TermScreen].
extension _AnsiParserSgr on AnsiParser {
  void _sgr(List<int> p) {
    if (p.isEmpty) {
      screen.sgrReset();
      return;
    }
    var i = 0;
    while (i < p.length) {
      final v = p[i];
      switch (v) {
        case 0:
          screen.sgrReset();
          break;
        case 1:
          screen.sgrBoldOn();
          break;
        case 2:
          screen.sgrDimOn();
          break;
        case 22:
          screen.sgrWeightOff();
          break;
        case 7:
          screen.sgrReverseOn();
          break;
        case 27:
          screen.sgrReverseOff();
          break;
        case 3:
          screen.sgrItalicOn();
          break;
        case 23:
          screen.sgrItalicOff();
          break;
        case 4:
          screen.sgrUnderlineOn();
          break;
        case 24:
          screen.sgrUnderlineOff();
          break;
        case 5:
          screen.sgrBlinkOn();
          break;
        case 25:
          screen.sgrBlinkOff();
          break;
        case 9:
          screen.sgrStrikeOn();
          break;
        case 29:
          screen.sgrStrikeOff();
          break;
        case 53:
          screen.sgrOverlineOn();
          break;
        case 55:
          screen.sgrOverlineOff();
          break;
        case 39:
          screen.sgrFg(255);
          break;
        case 49:
          screen.sgrBg(256);
          break;
        case 38:
          if (i + 2 < p.length && p[i + 1] == 5) {
            screen.sgrFg(p[i + 2]);
            i += 2;
          } else if (i + 4 < p.length && p[i + 1] == 2) {
            screen.sgrFgRgb((p[i + 2] << 16) | (p[i + 3] << 8) | p[i + 4]);
            i += 4;
          }
          break;
        case 48:
          if (i + 2 < p.length && p[i + 1] == 5) {
            screen.sgrBg(p[i + 2]);
            i += 2;
          } else if (i + 4 < p.length && p[i + 1] == 2) {
            screen.sgrBgRgb((p[i + 2] << 16) | (p[i + 3] << 8) | p[i + 4]);
            i += 4;
          }
          break;
        default:
          if (v >= 30 && v <= 37) {
            screen.sgrFg(v - 30);
          } else if (v >= 40 && v <= 47) {
            screen.sgrBg(v - 40);
          } else if (v >= 90 && v <= 97) {
            screen.sgrFg(8 + (v - 90));
          } else if (v >= 100 && v <= 107) {
            screen.sgrBg(8 + (v - 100));
          }
      }
      i++;
    }
  }
}
