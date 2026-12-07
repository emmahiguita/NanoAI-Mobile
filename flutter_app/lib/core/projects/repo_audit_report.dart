import 'project_indexer.dart';
import 'project_record.dart';

/// Hallazgo determinista de una auditoría de repositorio.
class RepoFinding {
  const RepoFinding({
    required this.severity,
    required this.kind,
    required this.path,
    this.line,
    this.detail = '',
  });

  final String severity;
  final String kind;
  final String path;
  final int? line;
  final String detail;

  String toMarkdown() {
    final location = line == null ? path : '$path:$line';
    final suffix = detail.isEmpty ? '' : ' — $detail';
    return '- [$severity] $kind en `$location`$suffix';
  }
}

/// Informe determinista de auditoría de un proyecto.
class RepoAuditReport {
  const RepoAuditReport({
    required this.project,
    required this.index,
    required this.findings,
    required this.score,
    required this.generatedAt,
  });

  final NanoProject project;
  final ProjectIndex index;
  final List<RepoFinding> findings;
  final int score;
  final DateTime generatedAt;

  /// Sintetiza el informe en Markdown compacto para el chat.
  String toMarkdown() {
    final topExtensions = index.byExtension.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final extensions = topExtensions
        .take(8)
        .map((entry) => '${entry.key.isEmpty ? '(sin ext)' : entry.key}=${entry.value}')
        .join(', ');
    final buffer = StringBuffer()
      ..writeln('## Auditoría de ${project.name}')
      ..writeln('- Raíz: `${project.rootPath}`')
      ..writeln('- Stack: ${index.stack}')
      ..writeln(
        '- Archivos: ${index.fileCount} '
        '(${(index.totalBytes / 1024).toStringAsFixed(1)} KB)',
      )
      ..writeln('- Extensiones: ${extensions.isEmpty ? 'n/d' : extensions}')
      ..writeln('- Clave: ${index.keyFiles.take(8).join(', ')}')
      ..writeln('- Score: $score/100')
      ..writeln()
      ..writeln('### Hallazgos');
    if (findings.isEmpty) {
      buffer.writeln('- Sin hallazgos deterministas.');
    } else {
      for (final finding in findings.take(40)) {
        buffer.writeln(finding.toMarkdown());
      }
    }
    if (index.truncated) {
      buffer.writeln('\n> Indexado truncado por límite de archivos.');
    }
    return buffer.toString().trim();
  }
}
