import 'package:flutter/widgets.dart';
import 'markdown_block_models.dart';

export 'markdown_block_models.dart';

/// Analizador de bloques Markdown que aísla tablas GFM sin alterar bloques de código.
///
/// Recorre línea por línea respetando vallas de código (` ``` ` / `~~~`) para que
/// las tuberías dentro de ejemplos de bash o código fuente nunca se interpreten
/// erróneamente como tablas, y normaliza el número de celdas por fila.
abstract final class MarkdownBlockParser {
  static final _delimiterCellRegex = RegExp(r'^:?-{2,}:?$');

  /// Detecta rápidamente si [input] contiene al menos una tabla GFM válida.
  static bool containsTable(String input) {
    if (!input.contains('|')) return false;
    return parse(input).any((b) => b is MarkdownTableBlock);
  }

  /// Divide [input] en bloques secuenciales de texto, código cercado y tablas GFM.
  static List<MarkdownBlock> parse(String input) {
    if (input.isEmpty ||
        (!input.contains('|') &&
            !input.contains('```') &&
            !input.contains('~~~'))) {
      return [MarkdownTextBlock(input)];
    }
    final lines = input.split('\n');
    final blocks = <MarkdownBlock>[];
    final textBuffer = <String>[];

    void flushText() {
      if (textBuffer.isEmpty) return;
      final joined = textBuffer.join('\n').trim();
      if (joined.isNotEmpty) {
        blocks.add(MarkdownTextBlock(joined));
      }
      textBuffer.clear();
    }

    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        final fence = trimmed.startsWith('```') ? '```' : '~~~';
        final lang = trimmed.substring(fence.length).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith(fence)) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        flushText();
        blocks.add(
          MarkdownCodeBlock(code: codeLines.join('\n'), language: lang),
        );
        continue;
      }

      if (i + 1 < lines.length &&
          _isTableHeaderPair(lines[i], lines[i + 1])) {
        final headers = _splitRow(lines[i]);
        final alignments = _parseAlignments(lines[i + 1], headers.length);
        final rows = <List<String>>[];
        i += 2;
        while (i < lines.length && _isTableBodyRow(lines[i])) {
          final cells = _splitRow(lines[i]);
          if (cells.any((c) => c.isNotEmpty)) {
            rows.add(_normalizeRow(cells, headers.length));
          }
          i++;
        }
        if (rows.isNotEmpty) {
          flushText();
          blocks.add(
            MarkdownTableBlock(
              headers: headers,
              rows: rows,
              alignments: alignments,
            ),
          );
          continue;
        }
      }

      textBuffer.add(line);
      i++;
    }

    flushText();
    return blocks.isEmpty ? [MarkdownTextBlock(input)] : blocks;
  }

  static bool _isTableHeaderPair(String headerLine, String delimiterLine) {
    if (!headerLine.contains('|') || !delimiterLine.contains('|')) return false;
    final headers = _splitRow(headerLine);
    final delimiters = _splitRow(delimiterLine);
    if (headers.length < 2 || delimiters.length < 2) return false;
    return delimiters.every((cell) => _delimiterCellRegex.hasMatch(cell.trim()));
  }

  static bool _isTableBodyRow(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('```') ||
        trimmed.startsWith('~~~')) {
      return false;
    }
    return trimmed.contains('|');
  }

  static List<String> _splitRow(String line) {
    var working = line.trim();
    if (working.startsWith('|')) working = working.substring(1);
    if (working.endsWith('|') && !working.endsWith(r'\|')) {
      working = working.substring(0, working.length - 1);
    }
    return working
        .split(RegExp(r'(?<!\\)\|'))
        .map(
          (c) => c
              .replaceAll(r'\|', '|')
              .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
              .trim(),
        )
        .toList();
  }

  static List<String> _normalizeRow(List<String> cells, int targetLength) {
    if (cells.length == targetLength) return cells;
    if (cells.length < targetLength) {
      return [...cells, ...List.filled(targetLength - cells.length, '')];
    }
    return [
      ...cells.sublist(0, targetLength - 1),
      cells.sublist(targetLength - 1).join(' · '),
    ];
  }

  static List<TextAlign> _parseAlignments(String delimiterLine, int count) {
    final raw = _splitRow(delimiterLine);
    return List<TextAlign>.generate(count, (i) {
      if (i >= raw.length) return TextAlign.start;
      final cell = raw[i].trim();
      final left = cell.startsWith(':');
      final right = cell.endsWith(':');
      if (left && right) return TextAlign.center;
      if (right) return TextAlign.end;
      return TextAlign.start;
    });
  }
}
