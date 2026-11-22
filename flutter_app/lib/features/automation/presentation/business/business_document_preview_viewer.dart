// business_document_preview_viewer.dart
// QUÉ HACE: Visor de documentos (PDF, Markdown, CSV, código y texto) limpio y directo.
// CÓMO FUNCIONA: Muestra directamente el contenido real del documento sin escenario 3D.
// POR QUÉ: Brinda lectura e inspección técnica limpia y rápida en iOS y Android (< 180 líneas).

import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:printing/printing.dart';
import '../../engine/business/business_document_library.dart';
import '../widgets/conversation_pdf_viewer.dart';
import 'business_document_actions.dart';
import 'business_document_code_viewer.dart';
import 'business_document_csv_viewer.dart';

part 'business_document_preview_body.part.dart';

/// Visor integrado limpio de Markdown editorial, tablas CSV, PDF y código fuente.
class BusinessDocumentPreviewViewer extends StatefulWidget {
  const BusinessDocumentPreviewViewer({super.key, required this.document, this.startIn3d = false});
  final BusinessDocument document;
  final bool startIn3d;

  static Future<void> show(BuildContext context, {required BusinessDocument document, bool startIn3d = false}) =>
      showNanoGlassWindow<void>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 740),
        builder: (_) => BusinessDocumentPreviewViewer(document: document, startIn3d: startIn3d),
      );

  @override
  State<BusinessDocumentPreviewViewer> createState() => _BusinessDocumentPreviewViewerState();
}

class _BusinessDocumentPreviewViewerState extends State<BusinessDocumentPreviewViewer> {
  static const _markdownExt = {'md', 'markdown'};
  static const _tabularExt = {'csv', 'tsv'};
  static const _codeExt = {
    'dart', 'kt', 'java', 'py', 'ts', 'tsx', 'js', 'jsx', 'sql', 'sh',
    'cpp', 'c', 'h', 'json', 'xml', 'yaml', 'yml', 'html', 'css', 'mmd', 'mermaid', 'puml', 'log',
  };
  static const _plainExt = {'txt'};

  late Future<String> _textFuture;
  String? _loadedContent;

  String get _ext => widget.document.extension.toLowerCase();
  bool get _isMarkdown => _markdownExt.contains(_ext);
  bool get _isTabular => _tabularExt.contains(_ext);
  bool get _isCode => _codeExt.contains(_ext);
  bool get _isText => _isMarkdown || _tabularExt.contains(_ext) || _isCode || _plainExt.contains(_ext);

  @override
  void initState() {
    super.initState();
    _textFuture = _isText ? _readText() : Future.value('');
  }

  Future<String> _readText() async {
    const maxBytes = 512 * 1024;
    final bytes = await widget.document.file.readAsBytes();
    final slice = bytes.length > maxBytes ? bytes.sublist(0, maxBytes) : bytes;
    final text = utf8.decode(slice, allowMalformed: true);
    final result = bytes.length > maxBytes ? '$text\n\n[Vista previa truncada a 512 KB]' : text;
    _loadedContent = result;
    return result;
  }

  Future<void> _copyContent() async {
    final text = _loadedContent;
    if (text == null || text.isEmpty) return;
    HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Contenido copiado al portapapeles.'), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final doc = widget.document;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              _formatBadge(_ext, isDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 14)),
                    Text('${doc.category} · ${_formatSize(doc.sizeBytes)}',
                        style: TextStyle(fontSize: 11.5, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
                  ],
                ),
              ),
              if (doc.isPdf)
                IconButton(
                  tooltip: 'Pantalla completa',
                  onPressed: () => ConversationPdfViewer.show(
                    context,
                    pathOrUrl: doc.file.path,
                    title: doc.name,
                  ),
                  icon: const Icon(CupertinoIcons.arrow_up_left_arrow_down_right, size: 17),
                ),
              if (_isText)
                IconButton(
                  tooltip: 'Copiar contenido',
                  onPressed: _copyContent,
                  icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
                ),
              IconButton(
                tooltip: 'Compartir documento',
                onPressed: () => BusinessDocumentActions.share(context: context, documents: [doc]),
                icon: const Icon(CupertinoIcons.share, size: 19),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 0.8),
        Flexible(
          child: _DocumentPreviewBody(
            document: doc,
            ext: _ext,
            isText: _isText,
            isMarkdown: _isMarkdown,
            isTabular: _isTabular,
            isCode: _isCode,
            textFuture: _textFuture,
          ),
        ),
      ],
    );
  }

  Widget _formatBadge(String ext, bool isDark) {
    final label = ext.isEmpty ? 'DOC' : ext.toUpperCase();
    final color = switch (ext) {
      'pdf' => const Color(0xFF38BDF8),
      'md' || 'markdown' => const Color(0xFF60A5FA),
      'csv' || 'tsv' => const Color(0xFF34D399),
      'json' || 'yaml' || 'yml' => const Color(0xFFFBBF24),
      'dart' || 'kt' || 'py' || 'js' || 'ts' => const Color(0xFFA78BFA),
      _ => isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), width: 0.8),
      ),
      child: Text(label, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }

  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(0)} KB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
