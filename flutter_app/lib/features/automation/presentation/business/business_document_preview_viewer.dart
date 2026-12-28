// business_document_preview_viewer.dart
//
// QUÉ HACE:
// Visor y editor integrado de documentos de Biblioteca (Markdown, código, CSV, TXT, imágenes y PDF)
// con escenario Libro 3D interactivo 360° en un único marco `GlassSurface` sin encabezados duplicados.
//
// CÓMO FUNCIONA:
// - Usa `NanoWindowChrome.contentOwned` y delega la cabecera a `_DocumentPreviewHeader` y la
//   Cara B a `_DocumentPreviewBody` para mantener responsabilidad única.
// - En modo edición (`_isEditing`), permite modificar el texto/Markdown/código y guardarlo
//   directamente en disco (`writeAsString`) notificando `onSaved`.
//
// POR QUÉ:
// Elimina saltos de altura al voltear Cara A/Cara B, suprime cajas anidadas y habilita edición real (< 199 líneas).

import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../engine/business/business_document_library.dart';
import '../reader/library_book_reader_screen.dart';
import 'business_document_actions.dart';
import 'business_document_code_viewer.dart';
import 'business_document_csv_viewer.dart';
import 'business_library_3d_controller.dart';
import 'business_library_3d_stage.dart';
import 'pdf_document_thumbnail.dart';

part 'business_document_preview_body.part.dart';
part 'business_document_preview_header.part.dart';

/// Visor y editor unificado con escenario Libro 3D, lectura Markdown/código e imágenes.
class BusinessDocumentPreviewViewer extends StatefulWidget {
  const BusinessDocumentPreviewViewer({super.key, required this.document, this.startIn3d = true, this.onSaved});
  final BusinessDocument document;
  final bool startIn3d;
  final VoidCallback? onSaved;

  static Future<void> show(
    BuildContext context, {
    required BusinessDocument document,
    bool startIn3d = true,
    VoidCallback? onSaved,
  }) => showNanoGlassWindow<void>(
    context: context,
    chrome: NanoWindowChrome.contentOwned,
    constraints: const BoxConstraints(maxWidth: 720, maxHeight: 680),
    builder: (_) => BusinessDocumentPreviewViewer(document: document, startIn3d: startIn3d, onSaved: onSaved),
  );

  @override
  State<BusinessDocumentPreviewViewer> createState() => _BusinessDocumentPreviewViewerState();
}

class _BusinessDocumentPreviewViewerState extends State<BusinessDocumentPreviewViewer>
    with SingleTickerProviderStateMixin {
  late final BusinessLibrary3dController _controller;
  late Future<String> _textFuture;
  final _editController = TextEditingController();
  String? _loadedContent;
  bool _isEditing = false, _saving = false;
  bool _contentLoaded = false, _isTruncated = false;

  String get _ext => widget.document.extension.toLowerCase();
  bool get _isMarkdown => _previewMarkdownExtensions.contains(_ext);
  bool get _isCode => _previewCodeExtensions.contains(_ext);
  bool get _isText => _isMarkdown || _isCode || _ext == 'txt';

  @override
  void initState() {
    super.initState();
    _controller = BusinessLibrary3dController(vsync: this, startOnBack: !widget.startIn3d);
    _textFuture = _isText ? _readText() : Future.value('');
  }

  @override
  void dispose() {
    _controller.dispose();
    _editController.dispose();
    super.dispose();
  }

  Future<String> _readText() async {
    const maxBytes = 512 * 1024;
    final bytes = await widget.document.file.readAsBytes();
    final truncated = bytes.length > maxBytes;
    final slice = truncated ? bytes.sublist(0, maxBytes) : bytes;
    final text = utf8.decode(slice, allowMalformed: true);
    final result = truncated ? '$text\n\n[Vista previa truncada a 512 KB]' : text;
    _loadedContent = result;
    _isTruncated = truncated;
    _contentLoaded = true;
    if (mounted) setState(() {});
    return result;
  }

  void _toggleEdit(bool reducedMotion) {
    if (_isEditing) {
      setState(() => _isEditing = false);
      return;
    }
    if (!_contentLoaded) {
      _snack('Espera a que termine de cargar el documento');
      return;
    }
    if (_isTruncated) {
      _snack('Los archivos mayores a 512 KB son de solo lectura');
      return;
    }
    _editController.text = _loadedContent ?? '';
    if (_controller.isFront) _controller.flip(reducedMotion: reducedMotion);
    setState(() => _isEditing = true);
  }

  Future<void> _saveEdit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = _editController.text;
      await widget.document.file.writeAsString(updated, encoding: utf8, flush: true);
      _loadedContent = updated;
      _textFuture = Future.value(updated);
      widget.onSaved?.call();
      if (!mounted) return;
      setState(() => _isEditing = _saving = false);
      _snack('Documento guardado');
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('No se pudo guardar el documento');
    }
  }

  Future<void> _copyContent() async {
    final text = _isEditing ? _editController.text : _loadedContent;
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _snack('Contenido copiado');
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final doc = widget.document;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final modalHeight = math.min(640.0, MediaQuery.sizeOf(context).height * 0.86);

    return SizedBox(
      height: modalHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: GlassSurface(
          interactive: false, padding: EdgeInsets.zero, radius: 22, blur: 24, opacity: 0.96, borderWidth: 0.8,
          tint: isDark
              ? const Color(0xFF111827).withValues(alpha: 0.90)
              : const Color(0xFFF8FAFC).withValues(alpha: 0.96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DocumentPreviewHeader(
                document: doc, isText: _isText, canEdit: _contentLoaded && !_isTruncated,
                isTruncated: _isTruncated, isEditing: _isEditing, saving: _saving,
                onFlip: () => _controller.flip(reducedMotion: reducedMotion),
                onToggleEdit: () => _toggleEdit(reducedMotion),
                onSave: _saveEdit,
                onCancelEdit: () => setState(() => _isEditing = false),
                onCopy: _copyContent,
                onShare: () => BusinessDocumentActions.share(context: context, documents: [doc]),
                onClose: () => Navigator.of(context).pop(),
              ),
              Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.3)),
              Expanded(
                child: BusinessLibrary3dStage(
                  document: doc, controller: _controller,
                  onFlip: () => _controller.flip(reducedMotion: reducedMotion),
                  backContent: _DocumentPreviewBody(
                    document: doc, ext: _ext, isText: _isText, isMarkdown: _isMarkdown,
                    isCode: _isCode, isEditing: _isEditing, editController: _editController,
                    textFuture: _textFuture, onSaved: widget.onSaved,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
