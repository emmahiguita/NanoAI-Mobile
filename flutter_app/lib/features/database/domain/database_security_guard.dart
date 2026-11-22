/// Excepción lanzada cuando una operación de base de datos o archivo viola las políticas de seguridad
class DatabaseSecurityException implements Exception {
  final String message;
  const DatabaseSecurityException(this.message);

  @override
  String toString() => 'DatabaseSecurityException: $message';
}

/// Valida rutas del diálogo de importación antes de abrir un archivo local.
class DatabaseSecurityGuard {
  /// Directorios del sistema expresamente prohibidos
  static const List<String> _forbiddenPathPrefixes = [
    '/system',
    '/proc',
    '/sys',
    '/etc',
    '/root',
    '/dev',
    '/vendor',
    '/apex',
    '/product',
  ];

  /// Extensiones de archivo válidas para hojas de cálculo y bases de datos locales
  static const Set<String> _allowedExtensions = {
    'csv',
    'tsv',
    'txt',
    'xlsx',
    'sqlite',
    'sqlite3',
    'db',
  };

  /// Valida que una ruta de archivo sea segura:
  /// 1. No contiene secuencias de escape de directorio ('..')
  /// 2. No contiene caracteres nulos o secuencias de control
  /// 3. No accede a rutas sensibles del sistema operativo
  /// 4. Cumple con extensiones aprobadas
  static String validateAndSanitizePath(
    String rawPath, {
    bool allowAnyExtension = false,
  }) {
    final clean = rawPath.trim();
    if (clean.isEmpty) {
      throw const DatabaseSecurityException(
        'La ruta de archivo no puede estar vacía.',
      );
    }

    // Prohibir secuencias de navegación de directorios (Path Traversal)
    if (clean.contains('..') ||
        clean.contains('\x00') ||
        clean.contains('\n') ||
        clean.contains('\r')) {
      throw const DatabaseSecurityException(
        'Intento de Path Traversal bloqueado: la ruta no puede contener ".." ni caracteres de control.',
      );
    }

    // Normalizar separadores
    final normalized = clean.replaceAll('\\', '/');

    // Bloquear rutas de sistema protegidas
    final lower = normalized.toLowerCase();
    for (final forbidden in _forbiddenPathPrefixes) {
      if (lower == forbidden || lower.startsWith('$forbidden/')) {
        throw DatabaseSecurityException(
          'Acceso denegado: el directorio $forbidden está protegido por la política de seguridad.',
        );
      }
    }

    // Validar extensión si aplica
    if (!allowAnyExtension) {
      final ext = normalized.split('.').last.toLowerCase();
      if (!_allowedExtensions.contains(ext)) {
        throw DatabaseSecurityException(
          'Tipo de archivo no permitido (.$ext). Tipos válidos: ${_allowedExtensions.join(", ")}.',
        );
      }
    }

    return normalized;
  }
}
