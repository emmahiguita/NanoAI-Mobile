/// Limpia Markdown, URLs y símbolos antes de sintetizar voz natural (OmniVoice).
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
    if (text.isNotEmpty &&
        !text.endsWith('.') &&
        !text.endsWith('?') &&
        !text.endsWith('!')) {
      text = '$text.';
    }
    return text;
  }
}
