part of 'adaptive_markdown_renderer.dart';

/// Construye la hoja de estilo Markdown canónica de Nano conectada a [NanoThemeExtension].
///
/// Funciona también con temas Material estándar cuando un módulo o diálogo
/// no inyecta [NanoThemeExtension], garantizando legibilidad global.
MarkdownStyleSheet buildAdaptiveMarkdownStyleSheet(
  BuildContext context, {
  required bool isUser,
}) {
  final ext = Theme.of(context).extension<NanoThemeExtension>();
  final colors = ext?.colors;
  final scheme = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  final onSurface = colors?.onSurface ?? scheme.onSurface;
  final onSurfaceVariant = colors?.onSurfaceVariant ?? scheme.onSurfaceVariant;
  final outlineVariant = colors?.outlineVariant ?? scheme.outlineVariant;
  final surface = colors?.surface ?? scheme.surface;
  final codeBg =
      colors?.codeBlockBg ??
      scheme.surfaceContainerHighest.withValues(alpha: 0.6);

  return MarkdownStyleSheet(
    a: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: onSurfaceVariant,
      fontFamily: 'Inter',
    ),
    p: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontSize: 15,
      height: 1.46,
      letterSpacing: -0.1,
      fontFamily: 'Inter',
      fontWeight: FontWeight.w400,
    ),
    h1: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.35,
      letterSpacing: -0.3,
      fontFamily: 'Inter',
    ),
    h2: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontSize: 17,
      fontWeight: FontWeight.w700,
      height: 1.35,
      letterSpacing: -0.2,
      fontFamily: 'Inter',
    ),
    h3: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontSize: 15.5,
      fontWeight: FontWeight.w600,
      height: 1.35,
      fontFamily: 'Inter',
    ),
    strong: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontWeight: FontWeight.w700,
      fontFamily: 'Inter',
    ),
    em: TextStyle(
      color: (isUser ? Colors.white : onSurface).withValues(alpha: 0.92),
      fontStyle: FontStyle.italic,
      fontFamily: 'Inter',
    ),
    listBullet: TextStyle(
      color: isUser ? Colors.white : onSurfaceVariant,
      fontSize: 14,
      fontFamily: 'Inter',
    ),
    code: TextStyle(
      backgroundColor: (isUser ? Colors.white : onSurface).withValues(
        alpha: isDark ? 0.14 : 0.07,
      ),
      color: isUser ? Colors.white : onSurface,
      fontFamily: 'JetBrainsMono',
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(
      color: isDark ? surface.withValues(alpha: 0.82) : codeBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: outlineVariant.withValues(alpha: 0.35),
        width: 0.8,
      ),
    ),
    blockquote: TextStyle(
      color: onSurfaceVariant,
      fontSize: 13.5,
      fontStyle: FontStyle.italic,
      fontFamily: 'Inter',
    ),
    blockquoteDecoration: BoxDecoration(
      color: onSurface.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(6),
      border: Border(left: BorderSide(color: onSurfaceVariant, width: 3)),
    ),
    tableBorder: TableBorder.all(
      color: outlineVariant.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(8),
    ),
    tableHead: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontWeight: FontWeight.w700,
      fontSize: 13,
      fontFamily: 'Inter',
    ),
    tableBody: TextStyle(
      color: onSurface,
      fontSize: 13.5,
      height: 1.42,
      fontFamily: 'Inter',
    ),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  );
}
