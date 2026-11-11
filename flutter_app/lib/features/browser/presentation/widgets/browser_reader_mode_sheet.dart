// QUÉ: Hoja flotante estilo Safari Reader Mode para Nano Browser.
// CÓMO: Presenta el artículo extraído por Readability con control de tipografía y lectura limpia.
// POR QUÉ: Permite leer noticias y artículos sin publicidad, popups ni distracciones (< 180 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../application/browser_readability_extractor.dart';
import 'browser_floating_panel.dart';

class BrowserReaderModeSheet extends StatefulWidget {
  final ReadabilityArticle article;

  const BrowserReaderModeSheet({super.key, required this.article});

  static Future<void> show({
    required BuildContext context,
    required ReadabilityArticle article,
  }) => showBrowserFloatingPanel<void>(
    context: context,
    maxWidth: 580,
    maxHeight: 680,
    builder: (_) => BrowserReaderModeSheet(article: article),
  );

  @override
  State<BrowserReaderModeSheet> createState() => _BrowserReaderModeSheetState();
}

class _BrowserReaderModeSheetState extends State<BrowserReaderModeSheet> {
  double _fontSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final words = widget.article.textContent.split(RegExp(r'\s+')).length;
    final readTimeMinutes = (words / 200).ceil().clamp(1, 60);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrowserFloatingHeader(
          title: 'Vista de lectura',
          subtitle: widget.article.siteName.isNotEmpty
              ? widget.article.siteName
              : 'Lectura limpia',
          icon: CupertinoIcons.doc_text,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Reducir letra',
                icon: const Icon(CupertinoIcons.textformat_size, size: 16),
                onPressed: _fontSize > 13
                    ? () => setState(() => _fontSize -= 1.5)
                    : null,
              ),
              IconButton(
                tooltip: 'Aumentar letra',
                icon: const Icon(CupertinoIcons.textformat_size, size: 21),
                onPressed: _fontSize < 24
                    ? () => setState(() => _fontSize += 1.5)
                    : null,
              ),
              IconButton(
                tooltip: 'Copiar texto',
                icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.article.textContent),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('📋 Texto del artículo copiado'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.article.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (widget.article.byline.isNotEmpty) ...[
                    Flexible(
                      child: Text(
                        widget.article.byline,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(' · ', style: TextStyle(color: Colors.grey)),
                  ],
                  Text(
                    '$readTimeMinutes min de lectura',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 16),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SelectableText(
              widget.article.textContent,
              style: TextStyle(
                fontSize: _fontSize,
                height: 1.65,
                color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
                fontFamilyFallback: const ['Georgia', 'serif'],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
