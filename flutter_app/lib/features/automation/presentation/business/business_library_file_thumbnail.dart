// business_library_file_thumbnail.dart
//
// QUÉ HACE:
// Renderiza la miniatura compacta para cada fila en la vista de Lista de la Biblioteca:
// página 1 real para PDFs, miniatura de imagen con manejo de error o Libro 3D (`Business3dFilePreview`).
//
// CÓMO FUNCIONA:
// - Elimina `File.existsSync()` síncrono en `build()` delegando la validación al `errorBuilder`
//   de `Image.file`.
// - Envuelve `Business3dFilePreview` en `FittedBox` con `Hero` para que también desde la vista
//   de Lista haya transición 3D fluida al escenario `BusinessLibrary3dStage`.
//
// POR QUÉ:
// Evita I/O bloqueante en el hilo UI durante el scroll y unifica el efecto de Libro 3D
// tanto en vista de Lista como en Cuadrícula (< 199 líneas).

import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';
import 'business_3d_file_preview.dart';
import 'pdf_document_thumbnail.dart';

/// Miniatura real para PDF/imagen y Libro 3D en miniatura para el resto de documentos.
class BusinessLibraryFileThumbnail extends StatelessWidget {
  final BusinessDocument document;

  const BusinessLibraryFileThumbnail({super.key, required this.document});

  @override
  Widget build(BuildContext context) {
    if (document.isPdf) {
      return PdfDocumentThumbnail(document: document, width: 42, height: 50);
    }
    if (document.isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Image.file(
          document.file,
          width: 42,
          height: 50,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(context),
        ),
      );
    }
    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 44,
      height: 52,
      child: Hero(
        tag: 'library_doc_${document.file.path}',
        child: FittedBox(
          fit: BoxFit.contain,
          child: Business3dFilePreview(document: document, isDark: isDark),
        ),
      ),
    );
  }
}
