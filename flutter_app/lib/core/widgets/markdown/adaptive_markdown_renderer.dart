import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../../theme/design_tokens.dart';
import 'adaptive_markdown_table.dart';
import 'markdown_block_parser.dart';

export 'adaptive_markdown_table.dart';
export 'markdown_block_parser.dart';

/// Renderizador adaptativo compartido de Markdown para Nano Mobile.
///
/// Resuelve globalmente el renderizado de respuestas generadas por modelos
/// locales o en la nube (Chat, Modo Lectura, Nano Everywhere, Chat de prueba MCP):
/// - Mide el ancho útil real con `LayoutBuilder`.
/// - Separa tablas GFM mediante [MarkdownBlockParser] y las delega en
///   [AdaptiveMarkdownTable] para aplicar transformación Table-to-Stack en
///   pantallas compactas y tablas con ancho mínimo garantizado en pantallas amplias.
/// - Conserva encabezados, listas, bloques de código, citas y selección de texto
///   sin partir palabras a mitad de sílaba ni ocultar información con elipsis.
class AdaptiveMarkdownRenderer extends StatelessWidget {
  const AdaptiveMarkdownRenderer({
    super.key,
    required this.data,
    this.styleSheet,
    this.selectable = true,
    this.isUser = false,
  });

  final String data;
  final MarkdownStyleSheet? styleSheet;
  final bool selectable;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle =
        styleSheet ??
        buildAdaptiveMarkdownStyleSheet(context, isUser: isUser);
    final blocks = MarkdownBlockParser.parse(data);

    if (blocks.length == 1 && blocks.first is MarkdownTextBlock) {
      return _buildMarkdownText(
        (blocks.first as MarkdownTextBlock).content,
        effectiveStyle,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          switch (blocks[i]) {
            MarkdownTextBlock(:final content) => _buildMarkdownText(
              content,
              effectiveStyle,
            ),
            MarkdownTableBlock() => AdaptiveMarkdownTable(
              table: blocks[i] as MarkdownTableBlock,
              styleSheet: effectiveStyle,
              isUser: isUser,
              selectable: selectable,
            ),
          },
        ],
      ],
    );
  }

  Widget _buildMarkdownText(String text, MarkdownStyleSheet style) {
    return MarkdownBody(
      data: text.isEmpty ? '...' : text,
      selectable: selectable,
      fitContent: isUser,
      softLineBreak: true,
      styleSheet: style,
    );
  }
}

/// Construye la hoja de estilo Markdown canónica de Nano conectada a [NanoThemeExtension].
///
/// Funciona también con temas Material estándar cuando un módulo o diálogo
/// de prueba no inyecta [NanoThemeExtension], garantizando legibilidad global.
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
  final primary = colors?.primary ?? scheme.primary;
  final outlineVariant = colors?.outlineVariant ?? scheme.outlineVariant;
  final surface = colors?.surface ?? scheme.surface;
  final codeBg =
      colors?.codeBlockBg ?? scheme.surfaceContainerHighest.withValues(alpha: 0.6);

  return MarkdownStyleSheet(
    p: TextStyle(
      color: isUser ? Colors.white : onSurface,
      fontSize: 15,
      height: 1.46,
      letterSpacing: -0.1,
      fontFamily: 'Inter',
      fontWeight: FontWeight.w400,
    ),
    h1: TextStyle(
      color: primary,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.35,
      letterSpacing: -0.3,
      fontFamily: 'Inter',
    ),
    h2: TextStyle(
      color: primary,
      fontSize: 17,
      fontWeight: FontWeight.w700,
      height: 1.35,
      letterSpacing: -0.2,
      fontFamily: 'Inter',
    ),
    h3: TextStyle(
      color: onSurface,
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
      color: primary,
      fontSize: 14,
      fontFamily: 'Inter',
    ),
    code: TextStyle(
      backgroundColor: primary.withValues(alpha: isDark ? 0.16 : 0.10),
      color: primary,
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
      color: primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(6),
      border: Border(left: BorderSide(color: primary, width: 3)),
    ),
    tableBorder: TableBorder.all(
      color: outlineVariant.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(8),
    ),
    tableHead: TextStyle(
      color: primary,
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
