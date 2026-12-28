// business_document_models.dart
//
// QUÉ HACE:
// Define los modelos inmutables de documentos (`BusinessDocument`) y carpetas (`BusinessFolderInfo`)
// reflejando metadatos reales del disco en la Biblioteca comercial.
//
// CÓMO FUNCIONA:
// - Extrae nombre y extensión de forma segura desde la URI del archivo sin lanzar `StateError`.
// - Clasifica formatos (PDF, imagen, video, hoja tabular incluyendo CSV y TSV).
//
// POR QUÉ:
// Mantiene el contrato de metadatos desacoplado de las operaciones de disco (< 50 líneas).

import 'dart:io';

/// Metadatos reales de un archivo; no contiene operaciones de almacenamiento.
final class BusinessDocument {
  const BusinessDocument(
    this.file,
    this.sizeBytes,
    this.modifiedAt,
    this.category,
  );
  final File file;
  final int sizeBytes;
  final DateTime modifiedAt;
  final String category;
  String get name =>
      file.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? file.path;
  String get extension =>
      name.contains('.') ? name.split('.').last.toLowerCase() : '';
  bool get isPdf => extension == 'pdf';
  bool get isEpub => extension == 'epub';
  bool get isBook =>
      isPdf ||
      isEpub ||
      const ['txt', 'md', 'markdown', 'docx', 'html', 'htm'].contains(extension);
  bool get isImage => const ['png', 'jpg', 'jpeg', 'webp', 'gif'].contains(extension);
  bool get isVideo => const ['mp4', 'mov', 'avi', 'mkv'].contains(extension);
  bool get isSheet => const ['xlsx', 'xls', 'csv', 'tsv'].contains(extension);
}

/// Una carpeta se presenta con su conteo y fecha observados en disco.
final class BusinessFolderInfo {
  const BusinessFolderInfo({
    required this.name,
    required this.itemCount,
    required this.modifiedAt,
  });
  final String name;
  final int itemCount;
  final DateTime modifiedAt;
}
