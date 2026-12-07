import 'dart:io';

import 'package:path/path.dart' as p;

/// Error controlado cuando una ruta intenta salir del proyecto activo.
class ProjectPathException implements Exception {
  const ProjectPathException(this.message, {this.path});

  final String message;
  final String? path;

  @override
  String toString() => path == null ? message : '$message ($path)';
}

/// Confinamiento de rutas al árbol del proyecto activo.
///
/// **QUÉ HACE:** Normaliza, valida y resuelve rutas solicitadas por el modelo
/// sin permitir `..` ni escapes por enlaces simbólicos.
/// **CÓMO FUNCIONA:** Combina `package:path` para la comparación léxica con
/// `resolveSymbolicLinks` para verificar el destino real cuando ya existe.
/// **POR QUÉ:** Un LLM no debe poder escribir fuera de la carpeta conectada.
abstract final class ProjectPathPolicy {
  /// Convierte una entrada del usuario en una raíz absoluta normalizada.
  static String normalizeRoot(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const ProjectPathException('La ruta del proyecto está vacía.');
    }
    return p.normalize(p.absolute(trimmed));
  }

  /// Resuelve [requested] dentro de [root] o lanza [ProjectPathException].
  static String resolveInside(String root, String requested) {
    final rootAbs = p.normalize(p.absolute(root));
    final candidate = p.normalize(
      p.isAbsolute(requested) ? requested : p.join(rootAbs, requested),
    );
    if (candidate != rootAbs && !p.isWithin(rootAbs, candidate)) {
      throw ProjectPathException(
        'Ruta fuera del proyecto activo.',
        path: requested,
      );
    }
    return candidate;
  }

  /// Verifica también el destino real, bloqueando symlinks que escapan.
  static Future<String> resolveRealInside(String root, String requested) async {
    final lexical = resolveInside(root, requested);
    final type = await FileSystemEntity.type(lexical, followLinks: true);
    if (type == FileSystemEntityType.notFound) return lexical;

    final realRoot = await Directory(root).resolveSymbolicLinks();
    final realTarget = await File(lexical).resolveSymbolicLinks();
    if (realTarget != realRoot && !p.isWithin(realRoot, realTarget)) {
      throw ProjectPathException(
        'El enlace simbólico apunta fuera del proyecto.',
        path: requested,
      );
    }
    return realTarget;
  }

  /// Indica si [candidate] está dentro de [root] sin lanzar excepciones.
  static bool contains(String root, String candidate) {
    final rootAbs = p.normalize(p.absolute(root));
    final target = p.normalize(p.absolute(candidate));
    return target == rootAbs || p.isWithin(rootAbs, target);
  }
}
