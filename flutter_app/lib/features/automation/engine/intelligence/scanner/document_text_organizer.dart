/// QUÉ HACE: Reconstruye texto OCR/PDF en párrafos naturales y profesionales,
///   uniendo palabras cortadas con guión al final de línea y preservando
///   títulos, listas, pares `Campo: Valor` y filas numéricas/tabulares.
/// CÓMO FUNCIONA: Divide el texto por bloques visuales (`\n\n`), detecta qué
///   líneas son estructurales (encabezados, viñetas, precios, campos) y une
///   únicamente las líneas continuas de prosa sin inventar ni alterar palabras.
/// POR QUÉ EXISTE: ML Kit OCR inserta saltos de línea al final de cada renglón
///   visual; sin reconstrucción, un párrafo se ve fragmentado e ilegible.
String organizeScannedText(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
  if (normalized.isEmpty) return '';

  final blocks = normalized.split(RegExp(r'\n{2,}'));
  final organizedBlocks = <String>[];
  for (final block in blocks) {
    final cleaned = _organizeBlock(block);
    if (cleaned.isNotEmpty) organizedBlocks.add(cleaned);
  }
  return organizedBlocks.join('\n\n').trim();
}

final _listItemRe = RegExp(r'^(?:[-•*·▪►]|\d+[.)]|[a-zA-Z][.)])\s+');
final _kvLineRe = RegExp(r'^[A-Za-zÁÉÍÓÚÑáéíóúñ0-9\s./-]{2,28}:\s+\S');
final _priceOrTableRe = RegExp(r'(?:[$€£]\s?\d|\d+[.,]\d{2}\s*$|\t|\s{3,}\S)');
final _hyphenBreakRe = RegExp(r'([A-Za-zÁÉÍÓÚÑáéíóúñ]{2,})-$');
final _lowerStartRe = RegExp(r'^[a-záéíóúñ,;.)\]¿¡]');
final _terminalPunctRe = RegExp(r'[.!?:…»"]$');

String _organizeBlock(String block) {
  final rawLines = block
      .split('\n')
      .map((l) => l.trim().replaceAll(RegExp(r' {2,}'), ' '))
      .where((l) => l.isNotEmpty)
      .toList();
  if (rawLines.isEmpty) return '';
  if (rawLines.length == 1) return rawLines.first;

  final out = <String>[];
  final buf = StringBuffer();

  void flush() {
    final text = buf.toString().trim();
    if (text.isNotEmpty) out.add(text);
    buf.clear();
  }

  for (var i = 0; i < rawLines.length; i++) {
    final line = rawLines[i];
    final isStructural = _isStructuralLine(line);

    if (buf.isEmpty) {
      buf.write(line);
      if (isStructural) flush();
      continue;
    }

    if (isStructural) {
      flush();
      buf.write(line);
      flush();
      continue;
    }

    final current = buf.toString();
    final hyphenMatch = _hyphenBreakRe.firstMatch(current);
    if (hyphenMatch != null && _lowerStartRe.hasMatch(line)) {
      final withoutHyphen = current.substring(0, current.length - 1);
      buf
        ..clear()
        ..write(withoutHyphen)
        ..write(line);
      continue;
    }

    final endsSentence = _terminalPunctRe.hasMatch(current);
    final startsLower = _lowerStartRe.hasMatch(line);
    if (!endsSentence || startsLower) {
      buf
        ..write(' ')
        ..write(line);
    } else {
      flush();
      buf.write(line);
    }
  }
  flush();
  return out.join('\n');
}

bool _isStructuralLine(String line) {
  if (_listItemRe.hasMatch(line)) return true;
  if (_kvLineRe.hasMatch(line)) return true;
  if (_priceOrTableRe.hasMatch(line)) return true;
  final letters = line.replaceAll(RegExp(r'[^A-Za-zÁÉÍÓÚÑáéíóúñ]'), '');
  if (letters.length >= 4 && letters == letters.toUpperCase() && line.length <= 60) {
    return true;
  }
  return false;
}
