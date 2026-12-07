/// Limpia Markdown, URLs, símbolos y convierte números a palabras antes de sintetizar voz.
///
/// QUÉ HACE: normaliza texto para lectura en voz alta: elimina formato Markdown, convierte
/// números a palabras en español ("69" → "sesenta y nueve"), símbolos a frases ("%" →
/// "por ciento", "°" → "grados") y quita caracteres que el frontend de VITS omite.
/// CÓMO FUNCIONA: cadena de [RegExp] en orden: markdown → URLs → símbolos → números.
/// POR QUÉ: el logcat mostró `Skip unknown character` del frontend de caracteres de
/// VITS CSS10 sobre dígitos y símbolos (% ° / –), produciendo frases con huecos.
library;

import 'spoken_units_normalizer.dart';

abstract final class SpokenTextCleaner {
  static final _codeBlock = RegExp(r'```[\s\S]*?```');
  static final _inlineCode = RegExp(r'`([^`]+)`');
  static final _bold = RegExp(r'\*\*([^*]+)\*\*');
  static final _italic = RegExp(r'\*([^*]+)\*');
  static final _underBold = RegExp(r'__([^_]+)__');
  static final _underItalic = RegExp(r'_([^_]+)_');
  static final _heading = RegExp(r'^#+\s*', multiLine: true);
  static final _bullets = RegExp(
    r'^[ \t]*(?:[\*\-•]|\d{1,2}[.)])[ \t]+',
    multiLine: true,
  );
  static final _mdLink = RegExp(r'\[([^\]]+)\]\([^\)]+\)');
  static final _url = RegExp(r'https?://\S+');
  static final _multiDots = RegExp(r'(?:\.{2,}|…)');
  static final _spaces = RegExp(r'[ \t]+');
  static final _number = RegExp(r'\d+(?:[.,]\d+)*');

  /// Devuelve texto limpio listo para lectura humana en voz alta.
  static String clean(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return '';
    text = text
        .replaceAll(_codeBlock, ' ')
        .replaceAllMapped(_inlineCode, (m) => m[1] ?? '')
        .replaceAllMapped(_bold, (m) => m[1] ?? '')
        .replaceAllMapped(_italic, (m) => m[1] ?? '')
        .replaceAllMapped(_underBold, (m) => m[1] ?? '')
        .replaceAllMapped(_underItalic, (m) => m[1] ?? '')
        .replaceAll(_heading, '')
        .replaceAll(_bullets, '')
        .replaceAllMapped(_mdLink, (m) => m[1] ?? '')
        .replaceAll(_url, 'enlace')
        .replaceAll(_multiDots, '.')
        .replaceAll(RegExp(r'\n+'), '. ')
        .replaceAll(_spaces, ' ')
        .trim();
    text = SpokenUnitsNormalizer.expand(text);
    text = _speakableSymbols(text);
    text = text.replaceAllMapped(_number, (m) => _speakNumber(m[0]!));
    // Emojis, flechas y símbolos no hablables: fuera (el frontend los omite con huecos).
    text = text.replaceAll(RegExp(r'[^\p{L}\p{N} .,!?¿¡]', unicode: true), ' ');
    // Caracteres que el frontend de VITS omite: quitarlos para evitar huecos.
    text = text.replaceAll(RegExp(r'["«»“”‘’\[\]{}<>]'), ' ');
    text = text.replaceAll(_spaces, ' ').trim();
    if (text.isNotEmpty &&
        !text.endsWith('.') &&
        !text.endsWith('?') &&
        !text.endsWith('!')) {
      text = '$text.';
    }
    return text;
  }

  /// Convierte símbolos comunes en frases hablables.
  static String _speakableSymbols(String text) => text
      .replaceAll('%', ' por ciento ')
      .replaceAll('°', ' grados ')
      .replaceAll('–', ' ')
      .replaceAll('—', ' ')
      .replaceAll('−', ' menos ')
      .replaceAll('/', ' ')
      .replaceAll(':', ' ')
      .replaceAll('·', ' ')
      .replaceAll('+', ' más ')
      .replaceAll('&', ' y ');

  /// Convierte un token numérico ("69", "3.5", "19,6") a palabras en español.
  static String _speakNumber(String token) {
    final parts = token.split(RegExp(r'[.,]'));
    final seps = RegExp(r'[.,]').allMatches(token).map((m) => m[0]).toList();
    final intPart = parts.first;
    if (intPart.isEmpty) return token;
    if (intPart.length > 9) {
      // Teléfonos/IDs: leer dígito a dígito para no generar números absurdos.
      return intPart.split('').map(_digitWords).join(' ');
    }
    var out = _numToWords(int.parse(intPart));
    for (var i = 1; i < parts.length; i++) {
      final dec = parts[i];
      if (dec.isEmpty) continue;
      final sep = i - 1 < seps.length && seps[i - 1] == ',' ? ' coma ' : ' punto ';
      out += dec.length > 9
          ? '$sep${dec.split('').map(_digitWords).join(' ')}'
          : '$sep${_numToWords(int.parse(dec))}';
    }
    return out;
  }

  static String _digitWords(String d) => switch (d) {
    '0' => 'cero', '1' => 'uno', '2' => 'dos', '3' => 'tres', '4' => 'cuatro',
    '5' => 'cinco', '6' => 'seis', '7' => 'siete', '8' => 'ocho', '9' => 'nueve',
    _ => '',
  };

  /// Números 0-999.999.999 a palabras en español (masculino genérico).
  static String _numToWords(int n) {
    if (n == 0) return 'cero';
    if (n < 0) return 'menos ${_numToWords(-n)}';
    if (n >= 1000000) {
      final m = n ~/ 1000000;
      final rest = n % 1000000;
      final head = m == 1 ? 'un millón' : '${_numToWords(m)} millones';
      return rest > 0 ? '$head ${_numToWords(rest)}' : head;
    }
    if (n >= 1000) {
      final k = n ~/ 1000;
      final rest = n % 1000;
      final head = k == 1 ? 'mil' : '${_numToWords(k)} mil';
      return rest > 0 ? '$head ${_numToWords(rest)}' : head;
    }
    if (n >= 100) {
      const cientos = [
        '', 'ciento', 'doscientos', 'trescientos', 'cuatrocientos',
        'quinientos', 'seiscientos', 'setecientos', 'ochocientos', 'novecientos',
      ];
      final c = n ~/ 100;
      final rest = n % 100;
      if (c == 1 && rest == 0) return 'cien';
      return rest > 0 ? '${cientos[c]} ${_numToWords(rest)}' : cientos[c];
    }
    if (n >= 30) {
      const decenas = [
        '', '', '', 'treinta', 'cuarenta', 'cincuenta',
        'sesenta', 'setenta', 'ochenta', 'noventa',
      ];
      final d = n ~/ 10;
      final rest = n % 10;
      return rest > 0 ? '${decenas[d]} y ${_numToWords(rest)}' : decenas[d];
    }
    const bajos = [
      'cero', 'uno', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho',
      'nueve', 'diez', 'once', 'doce', 'trece', 'catorce', 'quince',
      'dieciséis', 'diecisiete', 'dieciocho', 'diecinueve', 'veinte',
      'veintiuno', 'veintidós', 'veintitrés', 'veinticuatro', 'veinticinco',
      'veintiséis', 'veintisiete', 'veintiocho', 'veintinueve',
    ];
    return n < bajos.length ? bajos[n] : '$n';
  }
}
