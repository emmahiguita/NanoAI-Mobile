// browser_reader_mode_sheet.dart — Vista de lectura editorial superior a Speedreader.
//
// QUÉ HACE:
// Presenta artículos extraídos por Readability con 3 temas de papel (`Claro`, `Sepia`, `Noche`),
// tamaño de letra ajustable, copia limpia y guardado offline como archivo `.md` local.
//
// CÓMO FUNCIONA:
// Calcula tiempo estimado de lectura, adapta contraste tipográfico según el tema seleccionado
// y escribe una copia en `Documents/nano_library/` al pulsar *Guardar offline*.
//
// POR QUÉ EXISTE:
// Permite leer sin publicidad ni rastreadores incluso sin conexión (< 195 líneas, SRP).
library;

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../application/browser_readability_extractor.dart';
import 'browser_dialog_helper.dart';
import 'browser_floating_panel.dart';

enum _ReaderPaper { light, sepia, oled }

class BrowserReaderModeSheet extends StatefulWidget {
  final ReadabilityArticle article;

  const BrowserReaderModeSheet({super.key, required this.article});

  static Future<void> show({
    required BuildContext context,
    required ReadabilityArticle article,
  }) => showBrowserFloatingPanel<void>(
    context: context,
    maxWidth: 580,
    maxHeight: 690,
    builder: (_) => BrowserReaderModeSheet(article: article),
  );

  @override
  State<BrowserReaderModeSheet> createState() => _BrowserReaderModeSheetState();
}

class _BrowserReaderModeSheetState extends State<BrowserReaderModeSheet> {
  double _fontSize = 16.0;
  _ReaderPaper _paper = _ReaderPaper.oled;
  bool _paperPicked = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_paperPicked) {
      _paper = Theme.of(context).brightness == Brightness.dark ? _ReaderPaper.oled : _ReaderPaper.light;
    }
  }

  Future<void> _saveOffline() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/nano_library');
      if (!await dir.exists()) await dir.create(recursive: true);
      final safe = widget.article.title
          .replaceAll(RegExp(r'[^\w\s-]+', unicode: true), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final name = '${safe.isEmpty ? "articulo" : safe.substring(0, safe.length.clamp(0, 48))}.md';
      final md = StringBuffer()
        ..writeln('# ${widget.article.title}')
        ..writeln()
        ..writeln(widget.article.siteName.isNotEmpty ? '*${widget.article.siteName}*' : '')
        ..writeln(widget.article.byline.isNotEmpty ? 'Por ${widget.article.byline}' : '')
        ..writeln()
        ..writeln(widget.article.textContent);
      await File('${dir.path}/$name').writeAsString(md.toString(), flush: true);
      if (mounted) BrowserDialogHelper.showFeedback(context, 'Guardado offline: $name');
    } catch (_) {
      if (mounted) BrowserDialogHelper.showFeedback(context, 'No se pudo guardar el artículo');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, sub) = switch (_paper) {
      _ReaderPaper.light => (const Color(0xFFFBFBFB), const Color(0xFF18181B), const Color(0xFF52525B)),
      _ReaderPaper.sepia => (const Color(0xFFF4ECD8), const Color(0xFF3B2F2F), const Color(0xFF6B5B4B)),
      _ReaderPaper.oled => (const Color(0xFF0A0A0D), const Color(0xFFE5E7EB), const Color(0xFF9CA3AF)),
    };
    final words = widget.article.textContent.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final readMin = (words / 200).ceil().clamp(1, 60);

    return Container(
      color: bg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrowserFloatingHeader(
            title: 'Vista de lectura',
            subtitle: widget.article.siteName.isNotEmpty ? widget.article.siteName : '$readMin min · $words palabras',
            icon: CupertinoIcons.doc_text,
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(tooltip: 'Reducir letra', icon: const Icon(CupertinoIcons.textformat_size, size: 16), onPressed: _fontSize > 13 ? () => setState(() => _fontSize -= 1.5) : null),
                IconButton(tooltip: 'Aumentar letra', icon: const Icon(CupertinoIcons.textformat_size, size: 21), onPressed: _fontSize < 24 ? () => setState(() => _fontSize += 1.5) : null),
                IconButton(tooltip: 'Guardar offline', icon: Icon(_saving ? Icons.hourglass_top_rounded : Icons.bookmark_add_outlined, size: 19), onPressed: _saving ? null : _saveOffline),
                IconButton(
                  tooltip: 'Copiar texto',
                  icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: widget.article.textContent));
                    if (context.mounted) BrowserDialogHelper.showFeedback(context, 'Texto del artículo copiado');
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Row(
              children: [
                for (final (p, label) in const [(_ReaderPaper.light, 'Claro'), (_ReaderPaper.sepia, 'Sepia'), (_ReaderPaper.oled, 'Noche')]) ...[
                  ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 11.5)),
                    selected: _paper == p,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) { HapticFeedback.selectionClick(); setState(() { _paper = p; _paperPicked = true; }); },
                  ),
                  const SizedBox(width: 6),
                ],
                const Spacer(),
                Text('$readMin min', style: TextStyle(fontSize: 11.5, color: sub, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.article.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fg, height: 1.25)),
                if (widget.article.byline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(widget.article.byline, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: sub, fontWeight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          Divider(height: 14, color: sub.withValues(alpha: 0.25)),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
              child: SelectableText(
                widget.article.textContent,
                style: TextStyle(fontSize: _fontSize, height: 1.72, color: fg, fontFamilyFallback: const ['Georgia', 'serif']),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
