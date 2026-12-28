// business_document_preview_body.part.dart
//
// QUÉ HACE:
// Renderiza la Cara B (lectura y edición en vivo) del escenario 3D (`BusinessDocumentPreviewViewer`):
// editor de texto/Markdown/código, visor Markdown editorial, código fuente, imágenes con zoom o PDF.
//
// CÓMO FUNCIONA:
// - Si `isEditing` es verdadero, despliega un `TextField` expandible en `JetBrainsMono` sin bordes
//   intrusivos para editar y guardar el archivo directamente en disco.
// - Protege `Image.file` con `errorBuilder` para no mostrar errores visuales si falta la imagen.
//
// POR QUÉ:
// Garantiza lectura limpia sin errores de visor y edición directa del documento (< 199 líneas).

part of 'business_document_preview_viewer.dart';

const _previewMarkdownExtensions = {'md', 'markdown'};
const _previewCodeExtensions = {
  'dart', 'kt', 'java', 'py', 'ts', 'tsx', 'js', 'jsx', 'sql', 'sh',
  'cpp', 'c', 'h', 'json', 'xml', 'yaml', 'yml', 'html', 'css',
  'mmd', 'mermaid', 'puml', 'csv', 'tsv', 'log',
};

/// Cuerpo adaptativo del visor: editor inline, imagen con zoom, PDF con miniatura, Markdown o código.
class _DocumentPreviewBody extends StatelessWidget {
  const _DocumentPreviewBody({
    required this.document,
    required this.ext,
    required this.isText,
    required this.isMarkdown,
    required this.isCode,
    required this.isEditing,
    required this.editController,
    required this.textFuture,
    this.onSaved,
  });

  final BusinessDocument document;
  final String ext;
  final bool isText, isMarkdown, isCode, isEditing;
  final TextEditingController editController;
  final Future<String> textFuture;
  final VoidCallback? onSaved;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (isEditing && isText) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.45)),
          ),
          child: TextField(
            controller: editController,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: TextStyle(
              fontFamily: isCode || isMarkdown ? 'JetBrainsMono' : 'Inter',
              fontSize: 13,
              height: 1.5,
              color: colors.onSurface,
            ),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.all(14),
              border: InputBorder.none,
              hintText: 'Escribe el contenido del documento...',
            ),
          ),
        ),
      );
    }
    if (document.isImage) {
      return InteractiveViewer(
        minScale: 0.8,
        maxScale: 4.0,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                document.file,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined, size: 40, color: colors.onSurfaceVariant),
                    const SizedBox(height: 8),
                    const Text('No se pudo cargar la imagen'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (document.isPdf) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PdfDocumentThumbnail(document: document, width: 136, height: 180),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => LibraryBookReaderScreen.show(
                  context,
                  document: document,
                  onBookSaved: onSaved,
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('Abrir lector completo'),
              ),
            ],
          ),
        ),
      );
    }
    if (!isText) {
      return _centeredInfoAction(
        colors: colors,
        icon: document.isBook ? Icons.menu_book_rounded : Icons.insert_drive_file_outlined,
        message: document.isBook
            ? 'Libro .$ext listo para lectura paginada, índice y estudio IA'
            : 'Vista previa no disponible para .$ext',
        btnIcon: document.isBook ? Icons.menu_book_rounded : CupertinoIcons.share,
        btnLabel: document.isBook ? 'Leer libro completo' : 'Abrir / Compartir',
        onPressed: () => document.isBook
            ? LibraryBookReaderScreen.show(context, document: document, onBookSaved: onSaved)
            : BusinessDocumentActions.share(context: context, documents: [document]),
      );
    }
    return FutureBuilder<String>(
      future: textFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No se pudo leer el archivo.')));
        }
        final content = snap.data ?? '';
        if (content.isEmpty) {
          return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('(Archivo vacío)')));
        }
        if (isMarkdown) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AdaptiveMarkdownRenderer(data: content),
          );
        }
        if (ext == 'csv' || ext == 'tsv') {
          return BusinessDocumentCsvViewer(content: content, ext: ext);
        }
        if (isCode) {
          return BusinessDocumentCodeViewer(content: content, ext: ext);
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(content, style: TextStyle(fontSize: 13.5, height: 1.45, color: colors.onSurface)),
        );
      },
    );
  }

  Widget _centeredInfoAction({
    required ColorScheme colors,
    required IconData icon,
    required String message,
    required IconData btnIcon,
    required String btnLabel,
    required VoidCallback onPressed,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: colors.primary),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(btnIcon, size: 16),
            label: Text(btnLabel),
          ),
        ],
      ),
    ),
  );
}
