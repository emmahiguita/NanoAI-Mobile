import 'dart:io';

/// Resuelve rutas lógicas tipo Unix dentro de un directorio raíz sandbox.
///
/// Qué hace: traduce rutas virtuales (`/sub/archivo`, `../otra`) a rutas reales
/// del sistema de archivos anfitrión y viceversa, manteniendo `cwd` seguro.
/// Cómo funciona: normaliza segmentos `.` y `..` evitando escapar por encima
/// del directorio raíz `_root`, y corrige la extracción de nombres en
/// directorios (evitando el segmento vacío final de `uri.pathSegments`).
/// Por qué existe: centraliza el aislamiento de rutas del sandbox fuera de
/// los comandos individuales (Principio de Responsabilidad Única).
class RealFsPathResolver {
  RealFsPathResolver({required String root}) : _root = Directory(root) {
    try {
      _root.createSync(recursive: true);
    } catch (_) {}
  }

  final Directory _root;

  /// Directorio de trabajo lógico actual (estilo Unix). Inicia en `/`.
  String cwd = '/';

  String get rootPath => _root.path;

  /// Convierte un path virtual [p] al path real en disco sin escapar del raíz.
  String resolve(String p) {
    // Normaliza separadores Windows (`\`) y descarta prefijos de unidad (`C:\`) para impedir escapes.
    var normalized = p.replaceAll('\\', '/').trim();
    normalized = normalized.replaceFirst(RegExp(r'^[a-zA-Z]:'), '');
    var parts = cwd == '/'
        ? <String>[]
        : cwd.split('/').where((s) => s.isNotEmpty).toList();
    if (normalized.startsWith('/')) parts = [];
    for (final seg in normalized.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (parts.isNotEmpty) parts.removeLast();
        continue;
      }
      parts.add(seg);
    }
    final rel = parts.join('/');
    final rootNorm = _root.path.replaceAll('\\', '/');
    final candidate = rel.isEmpty ? rootNorm : '$rootNorm/$rel';
    if (candidate != rootNorm && !candidate.startsWith('$rootNorm/')) {
      return _root.path;
    }
    return rel.isEmpty ? _root.path : '${_root.path}/$rel';
  }

  /// Convierte un path real del disco a su ruta lógica relativa al `cwd`.
  String logical(String real) {
    final rootNorm = _root.path.replaceAll('\\', '/');
    final realNorm = real.replaceAll('\\', '/');
    final rel = realNorm.startsWith('$rootNorm/')
        ? realNorm.substring(rootNorm.length + 1)
        : realNorm;
    if (cwd == '/') return '/$rel';
    final c = cwd.endsWith('/') ? cwd : '$cwd/';
    return rel.startsWith(c.substring(1))
        ? rel.substring(c.length - 1)
        : '/$rel';
  }

  /// Cambia `cwd` al directorio destino validando su existencia real en disco.
  void cd(
    List<String> args,
    void Function(String) e,
  ) {
    final target = args.isEmpty ? '/' : args.first;
    final real = resolve(target);
    if (!Directory(real).existsSync()) {
      e('cd: $target: No such file or directory');
      return;
    }
    final rootNorm = _root.path.replaceAll('\\', '/');
    final realNorm = real.replaceAll('\\', '/');
    final rel = realNorm.startsWith('$rootNorm/')
        ? realNorm.substring(rootNorm.length + 1)
        : '';
    cwd = rel.isEmpty ? '/' : '/$rel';
  }

  /// Nombre base limpio de un [FileSystemEntity] (archivos y directorios).
  /// `uri.pathSegments.last` devuelve `''` para directorios en Dart; usar
  /// el path normalizado evita entradas en blanco en `ls` y `tree`.
  static String entityName(FileSystemEntity entity) {
    final norm = entity.path.replaceAll('\\', '/');
    final trimmed =
        norm.endsWith('/') && norm.length > 1 ? norm.substring(0, norm.length - 1) : norm;
    final idx = trimmed.lastIndexOf('/');
    return idx >= 0 ? trimmed.substring(idx + 1) : trimmed;
  }
}
