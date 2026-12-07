import 'dart:io';

import 'package:path/path.dart' as p;

import 'project_index_model.dart';

export 'project_index_model.dart';

/// Indexador determinista y acotado de un árbol de proyecto.
///
/// **QUÉ HACE:** Recorre la carpeta, ignora artefactos de build y devuelve un
/// resumen para el agente y para la auditoría.
/// **CÓMO FUNCIONA:** BFS con límite de archivos/profundidad; nunca sigue
/// enlaces simbólicos y tolera permisos denegados.
/// **POR QUÉ:** El modelo necesita contexto del proyecto sin volcar el repo.
class ProjectIndexer {
  const ProjectIndexer({this.maxFiles = 6000, this.maxDepth = 12});

  final int maxFiles;
  final int maxDepth;

  static const _ignoredDirs = {
    '.git',
    '.svn',
    '.hg',
    'node_modules',
    'build',
    'dist',
    '.dart_tool',
    '.next',
    '.nuxt',
    'target',
    '.gradle',
    '.idea',
    '.vscode',
    '.venv',
    'venv',
    '__pycache__',
    '.pytest_cache',
    '.ruff_cache',
    'vendor',
    '.cargo',
    'graphify-out',
    '.repo-guardian',
    'llama.cpp-source',
    'llama-prebuilt',
    'whisper.cpp',
  };

  static const _keyNames = {
    'pubspec.yaml',
    'package.json',
    'cargo.toml',
    'go.mod',
    'pom.xml',
    'build.gradle',
    'build.gradle.kts',
    'settings.gradle',
    'settings.gradle.kts',
    'requirements.txt',
    'pyproject.toml',
    'gemfile',
    'composer.json',
    'dockerfile',
    'docker-compose.yml',
    'makefile',
    'readme.md',
    'agents.md',
    'analysis_options.yaml',
    'tsconfig.json',
    '.gitignore',
  };

  /// Indexa [root] y devuelve un resumen acotado.
  Future<ProjectIndex> index(String root) async {
    final rootAbs = p.normalize(p.absolute(root));
    final files = <ProjectFileEntry>[];
    final keyFiles = <String>[];
    final byExtension = <String, int>{};
    var totalBytes = 0;
    var truncated = false;

    final queue = <({Directory dir, int depth})>[
      (dir: Directory(rootAbs), depth: 0),
    ];

    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (current.depth > maxDepth) continue;
      try {
        await for (final entity in current.dir.list(followLinks: false)) {
          final name = p.basename(entity.path);
          if (entity is Directory) {
            if (_ignoredDirs.contains(name)) continue;
            queue.add((dir: entity, depth: current.depth + 1));
            continue;
          }
          if (entity is! File) continue;
          if (files.length >= maxFiles) {
            truncated = true;
            break;
          }
          final stat = await entity.stat();
          if (stat.type == FileSystemEntityType.notFound) continue;
          final rel = p.relative(entity.path, from: rootAbs);
          final ext = p.extension(name).toLowerCase();
          files.add(
            ProjectFileEntry(
              relativePath: rel,
              sizeBytes: stat.size,
              extension: ext,
            ),
          );
          totalBytes += stat.size;
          byExtension[ext] = (byExtension[ext] ?? 0) + 1;
          if (_keyNames.contains(name.toLowerCase()) && keyFiles.length < 24) {
            keyFiles.add(rel);
          }
        }
      } on FileSystemException {
        // Carpeta ilegible: se omite sin abortar el indexado completo.
      }
      if (truncated) break;
    }

    return ProjectIndex(
      rootPath: rootAbs,
      files: List.unmodifiable(files),
      byExtension: Map.unmodifiable(byExtension),
      keyFiles: List.unmodifiable(keyFiles),
      stack: _detectStack(byExtension: byExtension, keyFiles: keyFiles),
      totalBytes: totalBytes,
      truncated: truncated,
    );
  }

  /// Deduce el stack por manifiestos y extensiones dominantes.
  String _detectStack({
    required Map<String, int> byExtension,
    required List<String> keyFiles,
  }) {
    final keys = keyFiles.map((value) => p.basename(value).toLowerCase()).toSet();
    final stacks = <String>[];
    if (keys.contains('pubspec.yaml')) stacks.add('flutter');
    if (keys.contains('package.json')) stacks.add('node');
    if (keys.contains('cargo.toml')) stacks.add('rust');
    if (keys.contains('go.mod')) stacks.add('go');
    if (keys.contains('requirements.txt') || keys.contains('pyproject.toml')) {
      stacks.add('python');
    }
    if (keys.contains('build.gradle') || keys.contains('build.gradle.kts')) {
      stacks.add('android');
    }
    if (stacks.isEmpty) {
      final dart = byExtension['.dart'] ?? 0;
      final ts = (byExtension['.ts'] ?? 0) + (byExtension['.tsx'] ?? 0);
      final py = byExtension['.py'] ?? 0;
      final rs = byExtension['.rs'] ?? 0;
      final max = [dart, ts, py, rs].reduce((a, b) => a > b ? a : b);
      if (max == 0) return 'unknown';
      if (max == dart) return 'flutter';
      if (max == ts) return 'node';
      if (max == py) return 'python';
      if (max == rs) return 'rust';
    }
    return stacks.length == 1 ? stacks.first : 'mixed:${stacks.join('+')}';
  }
}
