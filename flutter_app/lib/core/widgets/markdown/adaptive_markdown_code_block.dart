// adaptive_markdown_code_block.dart — Tarjeta interactiva de código y Mermaid para Markdown.
// QUÉ HACE: Renderiza bloques de código cercados con etiqueta de lenguaje y botón Copiar.
// CÓMO FUNCIONA: Consume [MarkdownCodeBlock] sin depender de paquetes transitivos de Markdown.
// POR QUÉ: Provee copiado rápido y claridad visual para código y Mermaid bajo 120 líneas.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'markdown_block_models.dart';

/// Tarjeta interactiva de código cercado con encabezado de lenguaje y botón Copiar.
class NanoMarkdownCodeBlock extends StatelessWidget {
  const NanoMarkdownCodeBlock({
    super.key,
    required this.block,
    this.selectable = true,
  });

  final MarkdownCodeBlock block;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final raw = block.code.trimRight();
    final language = block.language.trim();
    final isMermaid = language.toLowerCase() == 'mermaid';
    final scheme = Theme.of(context).colorScheme;
    final codeStyle = TextStyle(
      fontFamily: 'JetBrainsMono',
      fontSize: 12.5,
      height: 1.45,
      color: scheme.onSurface,
    );

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer.withValues(alpha: 0.65),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                Icon(
                  isMermaid
                      ? CupertinoIcons.flowchart
                      : CupertinoIcons.chevron_left_slash_chevron_right,
                  size: 13,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isMermaid
                        ? 'Diagrama Mermaid'
                        : (language.isEmpty ? 'Código' : language),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: raw.isEmpty
                      ? null
                      : () async {
                          HapticFeedback.lightImpact();
                          await Clipboard.setData(ClipboardData(text: raw));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Código copiado.'),
                                duration: Duration(seconds: 1),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.doc_on_doc, size: 12, color: scheme.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Copiar',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: selectable
                ? SelectableText(raw.isEmpty ? ' ' : raw, style: codeStyle)
                : Text(raw.isEmpty ? ' ' : raw, style: codeStyle),
          ),
        ],
      ),
    );
  }
}
