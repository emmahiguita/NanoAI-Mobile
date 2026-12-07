import 'project_record.dart';

/// Archivo indexado de un proyecto (sin contenido, solo metadatos).
class ProjectFileEntry {
  const ProjectFileEntry({
    required this.relativePath,
    required this.sizeBytes,
    required this.extension,
  });

  final String relativePath;
  final int sizeBytes;
  final String extension;
}

/// Resultado acotado del indexado de un proyecto.
class ProjectIndex {
  const ProjectIndex({
    required this.rootPath,
    required this.files,
    required this.byExtension,
    required this.keyFiles,
    required this.stack,
    required this.totalBytes,
    required this.truncated,
  });

  final String rootPath;
  final List<ProjectFileEntry> files;
  final Map<String, int> byExtension;
  final List<String> keyFiles;
  final String stack;
  final int totalBytes;
  final bool truncated;

  int get fileCount => files.length;

  /// Proyecto con el resumen del índice aplicado.
  NanoProject applyTo(NanoProject project) => project.copyWith(
    stack: stack,
    fileCount: fileCount,
    totalBytes: totalBytes,
    keyFiles: keyFiles,
  );
}
