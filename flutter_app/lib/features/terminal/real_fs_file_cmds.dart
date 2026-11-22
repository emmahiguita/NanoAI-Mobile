import 'dart:io';

import 'real_fs_paths.dart';

/// Comandos de manipulación y consulta de archivos sobre `dart:io`.
///
/// Qué hace: implementa `mkdir`, `touch`, `ls`, `cat`, `wc`, `grep`, `find`,
/// `head`, `tail`, `cp`, `mv` y `rm` operando directamente en disco.
/// Cómo funciona: traduce rutas con [RealFsPathResolver] para mantener el
/// sandbox aislado y usa `RealFsPathResolver.entityName` para listar carpetas
/// sin nombres vacíos.
/// Por qué existe: desacopla los comandos de sistema de archivos de la lógica
/// de procesos y de los comandos de texto/sistema.
class RealFsFileCommands {
  const RealFsFileCommands(this._paths);

  final RealFsPathResolver _paths;

  void mkdir(List<String> args, void Function(String) e) {
    if (args.isEmpty) {
      e('mkdir: falta operando');
      return;
    }
    for (final a in args) {
      Directory(_paths.resolve(a)).createSync(recursive: true);
    }
  }

  void touch(List<String> args, void Function(String) e) {
    if (args.isEmpty) {
      e('touch: falta operando');
      return;
    }
    for (final a in args) {
      File(_paths.resolve(a)).createSync(recursive: true);
    }
  }

  void ls(List<String> args, void Function(String) o, void Function(String) e) {
    final target = args.isEmpty ? _paths.cwd : args.first;
    final d = Directory(_paths.resolve(target));
    if (!d.existsSync()) {
      e('ls: $target: No such file or directory');
      return;
    }
    final entries = d.listSync().map(RealFsPathResolver.entityName).toList()
      ..sort();
    for (final n in entries) {
      o(n);
    }
  }

  void cat(List<String> args, void Function(String) o, void Function(String) e) {
    if (args.isEmpty) {
      e('cat: falta operando');
      return;
    }
    for (final a in args) {
      final f = File(_paths.resolve(a));
      if (!f.existsSync()) {
        e('cat: $a: No such file or directory');
        continue;
      }
      for (final line in f.readAsStringSync().split('\n')) {
        if (line.isNotEmpty) o(line);
      }
    }
  }

  void wc(List<String> args, void Function(String) o, void Function(String) e) {
    if (args.isEmpty) {
      e('wc: falta operando');
      return;
    }
    final f = File(_paths.resolve(args.last));
    if (!f.existsSync()) {
      e('wc: ${args.last}: No such file or directory');
      return;
    }
    final raw = f.readAsStringSync();
    final count = raw.isEmpty
        ? 0
        : (raw.endsWith('\n') ? raw.split('\n').length - 1 : raw.split('\n').length);
    o('$count ${args.last}');
  }

  void grep(List<String> args, void Function(String) o, void Function(String) e) {
    if (args.length < 2) {
      e('usage: grep [-i] PATRON ARCHIVO');
      return;
    }
    final ignoreCase = args[0] == '-i';
    final idx = ignoreCase ? 1 : 0;
    if (args.length <= idx + 1) {
      e('usage: grep [-i] PATRON ARCHIVO');
      return;
    }
    final pattern = ignoreCase ? args[idx].toLowerCase() : args[idx];
    final file = File(_paths.resolve(args[idx + 1]));
    if (!file.existsSync()) {
      e('grep: ${args[idx + 1]}: No such file or directory');
      return;
    }
    for (final line in file.readAsStringSync().split('\n')) {
      final hay = ignoreCase ? line.toLowerCase() : line;
      if (hay.contains(pattern)) o(line);
    }
  }

  void find(List<String> args, void Function(String) o, void Function(String) e) {
    final target = args.isEmpty ? _paths.cwd : args.first;
    final d = Directory(_paths.resolve(target));
    if (!d.existsSync()) {
      e('find: $target: No such file or directory');
      return;
    }
    void walk(Directory dir) {
      final entries = dir.listSync().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final x in entries) {
        o(_paths.logical(x.path));
        if (x is Directory) walk(x);
      }
    }

    o(_paths.logical(d.path));
    walk(d);
  }

  void headTail(
    List<String> args,
    void Function(String) o,
    void Function(String) e, {
    required bool head,
  }) {
    var n = 10;
    var fileArg = '';
    for (var i = 0; i < args.length; i++) {
      if (args[i] == '-n' && i + 1 < args.length) {
        n = int.tryParse(args[++i]) ?? n;
      } else {
        fileArg = args[i];
      }
    }
    if (fileArg.isEmpty) {
      e('${head ? "head" : "tail"}: falta operando');
      return;
    }
    final f = File(_paths.resolve(fileArg));
    if (!f.existsSync()) {
      e('${head ? "head" : "tail"}: $fileArg: No such file or directory');
      return;
    }
    final lines = f.readAsStringSync().split('\n');
    if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
    final pick = head
        ? lines.take(n)
        : lines.skip(lines.length - n < 0 ? 0 : lines.length - n);
    for (final l in pick) {
      o(l);
    }
  }
}
