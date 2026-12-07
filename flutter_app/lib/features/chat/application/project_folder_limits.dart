// project_folder_limits.dart — Cotas y filtros de lectura de proyectos locales.
//
// QUÉ HACE: Define límites de archivos, bytes y extensiones legibles.
// CÓMO FUNCIONA: Constantes compartidas por el lector de carpetas y su UI.
// POR QUÉ EXISTE: Mantiene el lector bajo el límite de líneas y una única
// fuente de verdad para poda de carpetas y formatos soportados.

/// Límites de lectura: protegen memoria y tamaño del prompt del modelo local.
abstract final class ProjectFolderLimits {
  static const int maxFiles = 160;
  static const int maxTotalChars = 220 * 1024;
  static const int maxFileBytes = 96 * 1024;
  static const int maxListedOmissions = 12;

  /// Carpetas de artefactos: se podan antes de descender, no se leen.
  static const Set<String> skippedDirectories = {
    '.git',
    '.dart_tool',
    '.gradle',
    '.idea',
    '.vscode',
    'node_modules',
    'build',
    'dist',
    'target',
    'vendor',
    'Pods',
    '.next',
    'coverage',
    '__pycache__',
    '.venv',
    'venv',
  };

  /// Solo se leen formatos de código, configuración y texto legible.
  static const Set<String> textExtensions = {
    'dart', 'kt', 'kts', 'java', 'swift', 'm', 'mm', 'c', 'h', 'cc', 'cpp',
    'hpp', 'cs', 'fs', 'fsx', 'py', 'js', 'jsx', 'ts', 'tsx', 'vue', 'svelte',
    'go', 'rs', 'rb', 'php', 'sql', 'sh', 'ps1', 'bat', 'md', 'txt', 'json',
    'yaml', 'yml', 'toml', 'ini', 'xml', 'html', 'css', 'scss', 'gradle',
    'properties', 'env', 'cmake', 'proto', 'graphql', 'tf',
  };

  /// Nombres generados o de bloqueo: aportan ruido y no código propio.
  static const Set<String> skippedFileNames = {
    'package-lock.json',
    'yarn.lock',
    'pnpm-lock.yaml',
    'pubspec.lock',
    'Cargo.lock',
    'poetry.lock',
    '.DS_Store',
  };
}
