import 'dart:io';

import 'real_fs_paths.dart';

/// Comandos de mutación de árbol de archivos (`cp`, `mv`, `rm`) sobre `dart:io`.
///
/// Qué hace: copia archivos o directorios recursivamente, renombra/mueve
/// respetando destino directorio y elimina archivos o árboles con `-r/-rf`.
/// Cómo funciona: resuelve rutas reales vía [RealFsPathResolver] y distingue
/// tipos con `FileSystemEntity.typeSync` antes de operar.
/// Por qué existe: mantiene `RealFsFileCommands` debajo de 200 líneas con
/// responsabilidades claras.
class RealFsMutateCommands {
  const RealFsMutateCommands(this._paths);

  final RealFsPathResolver _paths;

  void cp(List<String> args, void Function(String) e) {
    if (args.length < 2) {
      e('cp: faltan operandos');
      return;
    }
    final srcReal = _paths.resolve(args[0]);
    final dstReal = _paths.resolve(args[1]);
    final s = FileSystemEntity.typeSync(srcReal, followLinks: true);
    if (s == FileSystemEntityType.notFound) {
      e('cp: ${args[0]}: No such file or directory');
      return;
    }
    if (s == FileSystemEntityType.directory) {
      Directory(dstReal).createSync(recursive: true);
      for (final x in Directory(srcReal).listSync(recursive: true)) {
        final rel = x.path.substring(srcReal.length).replaceAll('\\', '/');
        final dest = '$dstReal$rel';
        if (x is File) {
          File(dest).parent.createSync(recursive: true);
          x.copySync(dest);
        } else if (x is Directory) {
          Directory(dest).createSync(recursive: true);
        }
      }
    } else {
      File(dstReal).parent.createSync(recursive: true);
      File(srcReal).copySync(dstReal);
    }
  }

  void mv(List<String> args, void Function(String) e) {
    if (args.length < 2) {
      e('mv: faltan operandos');
      return;
    }
    final src = _paths.resolve(args[0]);
    final dst = _paths.resolve(args[1]);
    final type = FileSystemEntity.typeSync(src, followLinks: true);
    if (type == FileSystemEntityType.notFound) {
      e('mv: ${args[0]}: No such file or directory');
      return;
    }
    final segs = args[0].split('/').where((s) => s.isNotEmpty).toList();
    final base = segs.isEmpty ? '' : segs.last;
    final dstType = FileSystemEntity.typeSync(dst, followLinks: false);
    final dest = dstType == FileSystemEntityType.directory ? '$dst/$base' : dst;
    if (type == FileSystemEntityType.directory) {
      Directory(src).renameSync(dest);
    } else {
      File(src).renameSync(dest);
    }
  }

  void rm(List<String> args, void Function(String) e) {
    if (args.isEmpty) {
      e('rm: falta operando');
      return;
    }
    var recursive = false;
    final targets = <String>[];
    for (final a in args) {
      if (a == '-r' || a == '-rf' || a == '-f') {
        recursive = true;
      } else {
        targets.add(a);
      }
    }
    for (final t in targets) {
      final p = _paths.resolve(t);
      final type = FileSystemEntity.typeSync(p, followLinks: true);
      if (type == FileSystemEntityType.notFound) continue;
      if (type == FileSystemEntityType.directory) {
        if (!recursive) {
          e('rm: $t: es un directorio (usa -r)');
          continue;
        }
        Directory(p).deleteSync(recursive: true);
      } else {
        File(p).deleteSync();
      }
    }
  }
}
