// business_folder_library.dart
//
// QUÉ HACE:
// Administra el ciclo de vida de carpetas comerciales dentro de la biblioteca privada de Nano:
// inicialización bajo demanda, listado ordenado, renombrado sin colisiones y borrado seguro.
//
// CÓMO FUNCIONA:
// - Siembra las carpetas por defecto solo cuando la raíz del negocio aún no tiene subcarpetas,
//   evitando recrear carpetas que el usuario renombró o eliminó explícitamente.
// - Ordena de forma determinista (orden base primero y personalizadas alfabéticamente).
//
// POR QUÉ:
// Respeta las acciones CRUD reales del usuario y mantiene la barra de carpetas estable (< 110 líneas).

import 'dart:io';
import 'business_document_models.dart';
import 'business_document_paths.dart';

/// Operaciones de carpetas; todas validan alcance antes de mutar el disco.
final class BusinessFolderLibrary {
  const BusinessFolderLibrary();
  static const defaults = [
    'Catálogos',
    'Servicios',
    'Clientes',
    'Imágenes',
    'Cotizaciones',
    'Otros',
  ];

  static final List<String> _defaultOrder = [
    for (final name in defaults) safeBusinessSegment(name),
  ];

  /// Mantiene la ruta existente sin migrar ni renombrar documentos del usuario.
  Future<Directory> root(String business) async {
    final base = await businessLibraryRoot();
    final path = await checkedBusinessChild(base, business);
    return Directory(path).create(recursive: true);
  }

  Future<Directory> folder(String business, String category) async {
    final base = await root(business);
    final path = await checkedBusinessChild(base, category);
    return Directory(path).create(recursive: true);
  }

  /// Cuenta archivos reales sin seguir enlaces y respeta carpetas borradas o renombradas.
  Future<List<BusinessFolderInfo>> list(String business) async {
    final base = await root(business);
    var dirs = await _listDirectories(base);
    if (dirs.isEmpty) {
      for (final name in defaults) {
        await folder(business, name);
      }
      dirs = await _listDirectories(base);
    }
    final result = <BusinessFolderInfo>[];
    for (final entity in dirs) {
      final name = entity.uri.pathSegments
          .where((part) => part.isNotEmpty)
          .last;
      final count = await entity
          .list(followLinks: false)
          .where((entry) => entry is File && !entry.path.endsWith('.DS_Store'))
          .length;
      result.add(
        BusinessFolderInfo(
          name: name,
          itemCount: count,
          modifiedAt: (await entity.stat()).modified,
        ),
      );
    }
    result.sort((a, b) {
      final ia = _defaultOrder.indexOf(a.name.toLowerCase());
      final ib = _defaultOrder.indexOf(b.name.toLowerCase());
      if (ia != -1 && ib != -1) return ia.compareTo(ib);
      if (ia != -1) return -1;
      if (ib != -1) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  Future<List<Directory>> _listDirectories(Directory base) async {
    final dirs = <Directory>[];
    await for (final entity in base.list(followLinks: false)) {
      if (entity is Directory) dirs.add(entity);
    }
    return dirs;
  }

  /// No permite sobrescribir una carpeta destino existente.
  Future<void> rename(String business, String oldName, String newName) async {
    final base = await root(business);
    final oldPath = await checkedBusinessChild(base, oldName);
    final newPath = await checkedBusinessChild(base, newName);
    if (oldPath == newPath) return;
    if (await FileSystemEntity.type(newPath) != FileSystemEntityType.notFound) {
      throw ArgumentError('Ya existe una carpeta con ese nombre.');
    }
    final oldDirectory = Directory(oldPath);
    if (await oldDirectory.exists()) await oldDirectory.rename(newPath);
  }

  /// El borrado queda limitado a un hijo validado, nunca al negocio ni a su padre.
  Future<void> delete(String business, String name) async {
    final base = await root(business);
    final target = Directory(await checkedBusinessChild(base, name));
    if (await target.exists()) await target.delete(recursive: true);
  }
}
