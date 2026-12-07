import 'dart:io';

import 'package:path/path.dart' as p;

import 'project_indexer.dart';
import 'project_path_policy.dart';
import 'project_record.dart';
import 'repo_audit_report.dart';

/// Auditor de repositorio basado solo en evidencia local.
///
/// **QUÉ HACE:** Detecta TODOs, posibles secretos, archivos grandes y ausencias
/// estructurales (README, CI, tests) sin ejecutar código del proyecto.
/// **CÓMO FUNCIONA:** Lee solo archivos de texto pequeños y acota el escaneo;
/// nunca imprime el valor de un secreto, solo su ubicación y tipo.
/// **POR QUÉ:** Da al agente un diagnóstico reproducible y barato.
class RepoAuditor {
  const RepoAuditor({this.maxTextFiles = 400, this.maxFileBytes = 256 * 1024});

  final int maxTextFiles;
  final int maxFileBytes;

  static const _textExtensions = {
    '.dart', '.ts', '.tsx', '.js', '.jsx', '.py', '.rs', '.go', '.java',
    '.kt', '.kts', '.c', '.h', '.cpp', '.hpp', '.cs', '.md', '.yaml', '.yml',
    '.json', '.toml', '.gradle', '.xml', '.sh', '.ps1',
  };

  static final _secretPatterns = <String, RegExp>{
    'posible clave AWS': RegExp(r'AKIA[0-9A-Z]{16}'),
    'posible token GitHub': RegExp(r'gh[pousr]_[A-Za-z0-9]{20,}'),
    'posible clave privada': RegExp(r'-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----'),
    'posible API key': RegExp(
      r'''(api[_-]?key|secret|token)["']?\s*[:=]\s*["'][A-Za-z0-9_-]{16,}["']''',
      caseSensitive: false,
    ),
  };

  /// Ejecuta la auditoría sobre el proyecto y su índice ya calculado.
  Future<RepoAuditReport> audit(NanoProject project, ProjectIndex index) async {
    final findings = <RepoFinding>[];
    final keyNames = index.keyFiles
        .map((value) => p.basename(value).toLowerCase())
        .toSet();

    if (!keyNames.contains('readme.md')) {
      findings.add(const RepoFinding(
        severity: 'media',
        kind: 'falta README.md',
        path: '.',
        detail: 'Sin documentación de entrada.',
      ));
    }
    final hasCi = index.files.any((file) =>
        file.relativePath.startsWith('.github/workflows/') ||
        file.relativePath == '.gitlab-ci.yml');
    if (!hasCi) {
      findings.add(const RepoFinding(
        severity: 'baja',
        kind: 'sin CI/CD',
        path: '.',
        detail: 'No se detectaron workflows.',
      ));
    }
    final hasTests = index.files.any((file) {
      final lower = file.relativePath.toLowerCase();
      return lower.contains('/test/') ||
          lower.contains('/tests/') ||
          lower.contains('_test.') ||
          lower.endsWith('.test.ts') ||
          lower.endsWith('.test.tsx');
    });
    if (!hasTests) {
      findings.add(const RepoFinding(
        severity: 'media',
        kind: 'sin tests detectables',
        path: '.',
        detail: 'No hay carpeta/sufijo de pruebas.',
      ));
    }

    var scanned = 0;
    for (final file in index.files) {
      if (scanned >= maxTextFiles) break;
      if (file.sizeBytes > maxFileBytes) {
        if (file.sizeBytes > 2 * 1024 * 1024) {
          findings.add(RepoFinding(
            severity: 'baja',
            kind: 'archivo grande',
            path: file.relativePath,
            detail: '${(file.sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB',
          ));
        }
        continue;
      }
      if (!_textExtensions.contains(file.extension)) continue;
      final path = ProjectPathPolicy.resolveInside(project.rootPath, file.relativePath);
      String content;
      try {
        content = await File(path).readAsString();
      } catch (_) {
        continue;
      }
      scanned++;
      _scanText(file.relativePath, content, findings);
    }

    final score = _score(findings);
    return RepoAuditReport(
      project: project,
      index: index,
      findings: List.unmodifiable(findings),
      score: score,
      generatedAt: DateTime.now(),
    );
  }

  void _scanText(String relPath, String content, List<RepoFinding> findings) {
    final lines = content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.contains('TODO') || line.contains('FIXME')) {
        findings.add(RepoFinding(
          severity: 'baja',
          kind: line.contains('FIXME') ? 'FIXME' : 'TODO',
          path: relPath,
          line: i + 1,
        ));
      }
      for (final entry in _secretPatterns.entries) {
        if (entry.value.hasMatch(line)) {
          findings.add(RepoFinding(
            severity: 'alta',
            kind: entry.key,
            path: relPath,
            line: i + 1,
            detail: 'valor no mostrado',
          ));
        }
      }
      if (findings.length >= 200) return;
    }
  }

  int _score(List<RepoFinding> findings) {
    var score = 100;
    for (final finding in findings) {
      score -= switch (finding.severity) {
        'alta' => 8,
        'media' => 4,
        _ => 1,
      };
    }
    return score.clamp(0, 100);
  }
}
