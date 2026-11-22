// business_document_preview_body.part.dart
// QUÉ HACE: Renderiza la Cara B (lectura interna) del visor de documentos estilo Tailscale:
// Markdown editorial, tablas interactivas CSV/TSV, código y texto con números de línea y lector PDF.
// CÓMO FUNCIONA: Despacha hacia AdaptiveMarkdownRenderer, BusinessDocumentCsvViewer o BusinessDocumentCodeViewer.
// POR QUÉ: Presenta cada formato con estética técnica limpia, tipografía adecuada y bajo 180 líneas.

part of 'business_document_preview_viewer.dart';

/// Cuerpo adaptativo del visor: imagen, PDF, Markdown, tablas CSV o código con números de línea.
class _DocumentPreviewBody extends StatelessWidget {
  const _DocumentPreviewBody({
    required this.document,
    required this.ext,
    required this.isText,
    required this.isMarkdown,
    required this.isTabular,
    required this.isCode,
    required this.textFuture,
  });

  final BusinessDocument document;
  final String ext;
  final bool isText, isMarkdown, isTabular, isCode;
  final Future<String> textFuture;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;

    if (document.isImage) {
      return InteractiveViewer(
        minScale: 0.8,
        maxScale: 4.0,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(document.file, fit: BoxFit.contain),
            ),
          ),
        ),
      );
    }

    if (document.isPdf) {
      return InteractiveViewer(
        minScale: 1.0,
        maxScale: 6.0,
        child: PdfPreview(
          build: (_) => document.file.readAsBytes(),
          useActions: false,
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          scrollViewDecoration: const BoxDecoration(color: Colors.transparent),
          pdfPreviewPageDecoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          loadingWidget: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          onError: (_, error) => Center(
            child: Text(
              'No se pudo renderizar el PDF.',
              style: TextStyle(color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
            ),
          ),
        ),
      );
    }

    if (!isText) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.doc, size: 40, color: colors.primary),
            const SizedBox(height: 12),
            Text(
              'Vista previa no disponible para archivos .$ext',
              textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => BusinessDocumentActions.share(context: context, documents: [document]),
              icon: const Icon(CupertinoIcons.share, size: 16),
              label: const Text('Compartir archivo'),
            ),
          ],
        ),
      );
    }

    return FutureBuilder<String>(
      future: textFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snap.hasError) {
          return const Center(child: Text('No fue posible leer el archivo.'));
        }
        final content = snap.data ?? '';
        if (content.isEmpty) {
          return const Center(child: Text('(Archivo vacío)', style: TextStyle(color: Colors.grey)));
        }
        if (isTabular) {
          return BusinessDocumentCsvViewer(content: content, ext: ext);
        }
        if (isMarkdown) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: AdaptiveMarkdownRenderer(data: content),
          );
        }
        if (!isCode) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: SelectableText(
              content,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14.5,
                height: 1.55,
                color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
              ),
            ),
          );
        }
        return BusinessDocumentCodeViewer(content: content, ext: ext);
      },
    );
  }
}
