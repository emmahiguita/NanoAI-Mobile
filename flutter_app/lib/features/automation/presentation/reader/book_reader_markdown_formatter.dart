// book_reader_markdown_formatter.dart — Formateador editorial y sanitizador TTS para Biblioteca.
//
// QUÉ HACE:
// 1. Convierte párrafos con Markdown (`**negrita**`, `*cursiva*`, `` `código` ``, `# títulos`,
//    `[enlaces](url)`, listas `-/*`, citas `>` y tablas `|`) en [TextSpan] tipográficos limpios
//    sin mostrar asteriscos ni símbolos crudos en el Modo Lectura.
// 2. Sanitiza cualquier bloque de texto en [toSpeechText] para que el motor TTS lea prosa
//    natural fluida sin pronunciar signos ni trabarse en separadores (`---`, `|---|`).
//
// CÓMO FUNCIONA:
// Aplica parsing ligero en una sola pasada con expresiones regulares compiladas (cero
// dependencias externas, cero impacto en el tamaño del APK).
//
// POR QUÉ EXISTE:
// Garantiza lectura visual y hablada profesional en `LibraryBookReaderScreen` (< 170 líneas, SRP).
library;

import 'package:flutter/material.dart';

/// Tipo estructural detectado para un párrafo de lectura.
enum BookParagraphKind { divider, heading1, heading2, heading3, quote, body }

/// Utilidades puras de formato tipográfico y limpieza de voz para el lector de Biblioteca.
abstract final class BookReaderMarkdownFormatter {
  static final RegExp _dividerRe = RegExp(r'^(\s*[-*_]\s*){3,}$');
  static final RegExp _tableRuleRe = RegExp(r'^\s*\|?(\s*:?-+:?\s*\|)+\s*:?-+:?\s*\|?\s*$');
  static final RegExp _headingRe = RegExp(r'^(#{1,6})\s+');
  static final RegExp _bulletRe = RegExp(r'^\s*[-*+]\s+');
  static final RegExp _quoteRe = RegExp(r'^\s*>\s?');
  static final RegExp _linkRe = RegExp(r'\[([^\]]+)\]\(([^)]+)\)');
  static final RegExp _htmlTagRe = RegExp(r'<[^>]+>');
  static final RegExp _inlineTokenRe = RegExp(
    r'(\*\*[^*]+\*\*|__[^_]+__|\*[^*\n]+\*|_[^_\n]+_|`[^`]+`)',
  );

  /// Clasifica el tipo editorial del párrafo [raw].
  static BookParagraphKind classify(String raw) {
    final t = raw.trim();
    if (t.isEmpty || _dividerRe.hasMatch(t) || _tableRuleRe.hasMatch(t)) {
      return BookParagraphKind.divider;
    }
    final h = _headingRe.firstMatch(t);
    if (h != null) {
      final level = h.group(1)!.length;
      if (level == 1) return BookParagraphKind.heading1;
      if (level == 2) return BookParagraphKind.heading2;
      return BookParagraphKind.heading3;
    }
    if (t.startsWith('>')) return BookParagraphKind.quote;
    return BookParagraphKind.body;
  }

  /// Calcula el estilo editorial del párrafo según [kind], fuente y tamaño base.
  static TextStyle resolveStyle({
    required BookParagraphKind kind,
    required String? fontFamily,
    required double baseSize,
    required double lineHeight,
    required Color ink,
    required Color inkMuted,
    required bool isFirstShort,
  }) {
    final isHeading = kind == BookParagraphKind.heading1 ||
        kind == BookParagraphKind.heading2 ||
        kind == BookParagraphKind.heading3 ||
        isFirstShort;
    final size = switch (kind) {
      BookParagraphKind.heading1 => baseSize + 5.0,
      BookParagraphKind.heading2 => baseSize + 3.0,
      BookParagraphKind.heading3 => baseSize + 1.5,
      _ => isHeading ? baseSize + 2.5 : baseSize,
    };
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: isHeading ? FontWeight.w700 : FontWeight.w400,
      fontStyle: kind == BookParagraphKind.quote ? FontStyle.italic : FontStyle.normal,
      height: lineHeight,
      color: kind == BookParagraphKind.quote ? inkMuted : ink,
    );
  }

  /// Construye un [TextSpan] editorial limpio sin asteriscos, almohadillas ni URLs crudas.
  static TextSpan toTextSpan(
    String raw, {
    required TextStyle baseStyle,
    required Color codeBg,
  }) {
    final normalized = _normalizeBlockForDisplay(raw);
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in _inlineTokenRe.allMatches(normalized)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: normalized.substring(cursor, m.start)));
      }
      final token = m.group(0)!;
      if ((token.startsWith('**') && token.endsWith('**')) ||
          (token.startsWith('__') && token.endsWith('__'))) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if ((token.startsWith('*') && token.endsWith('*')) ||
          (token.startsWith('_') && token.endsWith('_'))) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              fontSize: (baseStyle.fontSize ?? 16) * 0.9,
              backgroundColor: codeBg,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
      cursor = m.end;
    }

    if (cursor < normalized.length) {
      spans.add(TextSpan(text: normalized.substring(cursor)));
    }
    return TextSpan(style: baseStyle, children: spans);
  }

  /// Limpia un párrafo para lectura en voz alta natural (TTS), omitiendo símbolos y reglas.
  static String toSpeechText(String raw) {
    final t = raw.trim();
    if (t.isEmpty || _dividerRe.hasMatch(t) || _tableRuleRe.hasMatch(t)) return '';
    final lines = t.split(RegExp(r'\r?\n'));
    final cleanLines = <String>[];
    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty || line.startsWith('```') || _dividerRe.hasMatch(line) || _tableRuleRe.hasMatch(line)) {
        continue;
      }
      line = line.replaceFirst(_headingRe, '');
      line = line.replaceFirst(_quoteRe, '');
      line = line.replaceFirst(_bulletRe, '');
      line = line.replaceAllMapped(_linkRe, (m) => m.group(1) ?? '');
      line = line.replaceAll(_htmlTagRe, ' ');
      line = line.replaceAll(RegExp(r'[*_`~#]'), '');
      line = line.replaceAll('|', ', ');
      line = line.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
      if (line.isNotEmpty) cleanLines.add(line);
    }
    return cleanLines.join('. ');
  }

  static String _normalizeBlockForDisplay(String raw) {
    final lines = raw.trim().split(RegExp(r'\r?\n'));
    final out = <String>[];
    for (var line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('```') || _tableRuleRe.hasMatch(trimmed)) {
        continue;
      }
      var clean = trimmed;
      clean = clean.replaceFirst(_headingRe, '');
      clean = clean.replaceFirst(_quoteRe, '');
      clean = clean.replaceFirst(_bulletRe, '• ');
      clean = clean.replaceAllMapped(_linkRe, (m) => m.group(1) ?? '');
      clean = clean.replaceAll(_htmlTagRe, '');
      if (clean.startsWith('|') && clean.endsWith('|')) {
        clean = clean
            .substring(1, clean.length - 1)
            .split('|')
            .map((c) => c.trim())
            .where((c) => c.isNotEmpty)
            .join(' · ');
      }
      if (clean.isNotEmpty) out.add(clean);
    }
    return out.join('\n');
  }
}
