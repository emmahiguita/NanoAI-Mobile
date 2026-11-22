import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../../theme/design_tokens.dart';
import 'adaptive_markdown_media.dart';
import 'adaptive_markdown_table.dart';
import 'markdown_block_parser.dart';

export 'adaptive_markdown_table.dart';
export 'markdown_block_parser.dart';

part 'adaptive_markdown_stylesheet.part.dart';

/// Renderizador adaptativo compartido de Markdown para Nano Mobile.
///
/// Resuelve globalmente respuestas de modelos locales o en la nube:
/// - Separa tablas GFM (`AdaptiveMarkdownTable`) y bloques de código cercados
///   (`NanoMarkdownCodeBlock` con botón Copiar e indicador Mermaid).
/// - Activa apertura de enlaces (`onTapLink`) y visor modal con zoom para imágenes.
class AdaptiveMarkdownRenderer extends StatelessWidget {
  const AdaptiveMarkdownRenderer({
    super.key,
    required this.data,
    this.styleSheet,
    this.selectable = true,
    this.isUser = false,
    this.fitContent,
  });

  final String data;
  final MarkdownStyleSheet? styleSheet;
  final bool selectable;
  final bool isUser;
  final bool? fitContent;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle =
        styleSheet ?? buildAdaptiveMarkdownStyleSheet(context, isUser: isUser);
    final blocks = MarkdownBlockParser.parse(data);

    if (blocks.length == 1 && blocks.first is MarkdownTextBlock) {
      return _buildMarkdownText(
        context,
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
              context,
              content,
              effectiveStyle,
            ),
            MarkdownCodeBlock() => NanoMarkdownCodeBlock(
              block: blocks[i] as MarkdownCodeBlock,
              selectable: selectable,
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

  /// Renderiza texto Markdown interactivo: enlaces y visor modal de imágenes.
  Widget _buildMarkdownText(
    BuildContext context,
    String text,
    MarkdownStyleSheet style,
  ) {
    return MarkdownBody(
      data: text.isEmpty ? '...' : text,
      selectable: selectable,
      fitContent: fitContent ?? isUser,
      softLineBreak: true,
      styleSheet: style,
      onTapLink: (_, href, _) => openMarkdownLink(context, href),
      imageBuilder: (uri, _, alt) =>
          buildAdaptiveMarkdownImage(context, uri, alt: alt),
    );
  }
}
