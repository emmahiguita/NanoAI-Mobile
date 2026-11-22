import 'dart:io';

import 'real_fs_paths.dart';

/// Comandos de utilidad de texto, árbol, comparación y métricas reales.
///
/// Qué hace: implementa `expr`, `seq`, `basename`, `dirname`, `tree`, `diff`,
/// `df` y `free` en modo fallback `dart:io`.
/// Cómo funciona: opera sin simulaciones; `df` reporta error honesto sin
/// runtime Android, `free` lee `/proc/meminfo` real en Linux y `diff` protege
/// contra OOM/congelamiento limitando el tamaño de la matriz LCS.
/// Por qué existe: mantiene `RealFsShell` compacto y respeta SRP.
class RealFsTextCommands {
  const RealFsTextCommands(this._paths);

  final RealFsPathResolver _paths;
  static const int _maxDiffCells = 4000000;

  void expr(List<String> args, void Function(String) o, void Function(String) e) {
    if (args.length != 3) {
      e('usage: expr A OP B');
      return;
    }
    final a = int.tryParse(args[0]);
    final b = int.tryParse(args[2]);
    if (a == null || b == null) {
      e('expr: operando no numérico');
      return;
    }
    switch (args[1]) {
      case '+':
        o('${a + b}');
      case '-':
        o('${a - b}');
      case '*':
        o('${a * b}');
      case '/':
        o(b == 0 ? 'expr: division by zero' : '${a ~/ b}');
      default:
        e('expr: operador no soportado: ${args[1]}');
    }
  }

  void seq(List<String> args, void Function(String) o, void Function(String) e) {
    int? first, last, step = 1;
    if (args.length == 1) {
      last = int.tryParse(args[0]);
    } else if (args.length >= 2) {
      first = int.tryParse(args[0]);
      last = int.tryParse(args[1]);
      if (args.length >= 3) step = int.tryParse(args[2]);
    }
    if (last == null || step == null || step == 0) {
      e('usage: seq [PRIMERO] ULTIMO [PASO]');
      return;
    }
    final start = first ?? 1;
    for (var v = start; (step > 0) ? v <= last : v >= last; v += step) {
      o('$v');
    }
  }

  void basenameDirname(
    List<String> args,
    void Function(String) o,
    void Function(String) e, {
    required bool base,
  }) {
    if (args.isEmpty) {
      e('${base ? "basename" : "dirname"}: falta operando');
      return;
    }
    final p = args[0];
    final parts = p.split('/').where((s) => s.isNotEmpty).toList();
    if (base) {
      o(parts.isEmpty ? '/' : parts.last);
      return;
    }
    if (p.startsWith('/')) {
      o(parts.length <= 1 ? '/' : '/${parts.sublist(0, parts.length - 1).join("/")}');
    } else {
      o(parts.length <= 1 ? '.' : parts.sublist(0, parts.length - 1).join('/'));
    }
  }

  void tree(List<String> args, void Function(String) o, void Function(String) e) {
    final target = args.isEmpty ? _paths.cwd : args.first;
    final d = Directory(_paths.resolve(target));
    if (!d.existsSync()) {
      e('tree: $target: No such file or directory');
      return;
    }
    var dirs = 0;
    var files = 0;
    void walk(Directory dir, String prefix, String label) {
      if (label.isNotEmpty) o('$prefix$label');
      final entries = dir.listSync().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (var i = 0; i < entries.length; i++) {
        final x = entries[i];
        final last = i == entries.length - 1;
        final name = RealFsPathResolver.entityName(x);
        final branch = last ? '└── ' : '├── ';
        if (x is Directory) {
          dirs++;
          o('$prefix$branch$name/');
          walk(x, '$prefix${last ? "    " : "│   "}', '');
        } else {
          files++;
          o('$prefix$branch$name');
        }
      }
    }

    o(target);
    walk(d, '', '');
    o('');
    o('directorios: $dirs, archivos: $files');
  }

  void diff(List<String> args, void Function(String) o, void Function(String) e) {
    if (args.length < 2) {
      e('usage: diff ARCHIVO1 ARCHIVO2');
      return;
    }
    final f1 = File(_paths.resolve(args[0]));
    final f2 = File(_paths.resolve(args[1]));
    if (!f1.existsSync() || !f2.existsSync()) {
      e('diff: archivo no encontrado');
      return;
    }
    final a = f1.readAsStringSync().split('\n');
    final b = f2.readAsStringSync().split('\n');
    if (a.isNotEmpty && a.last.isEmpty) a.removeLast();
    if (b.isNotEmpty && b.last.isEmpty) b.removeLast();
    if (a.length * b.length > _maxDiffCells) {
      e('diff: archivos demasiado grandes para comparación en memoria');
      return;
    }
    final lcs = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
    for (var i = a.length - 1; i >= 0; i--) {
      for (var j = b.length - 1; j >= 0; j--) {
        lcs[i][j] = a[i] == b[j]
            ? lcs[i + 1][j + 1] + 1
            : (lcs[i + 1][j] > lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
      }
    }
    o('--- ${args[0]}');
    o('+++ ${args[1]}');
    var i = 0, j = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        i++;
        j++;
      } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
        o('-${a[i++]}');
      } else {
        o('+${b[j++]}');
      }
    }
    while (i < a.length) {
      o('-${a[i++]}');
    }
    while (j < b.length) {
      o('+${b[j++]}');
    }
  }

  void df(void Function(String) e) => e('df: almacenamiento no disponible');

  void free(void Function(String) o, void Function(String) e) {
    try {
      final raw = File('/proc/meminfo').readAsStringSync();
      final total = _meminfoKb(raw, 'MemTotal');
      final freeKb = _meminfoKb(raw, 'MemFree');
      final avail = _meminfoKb(raw, 'MemAvailable');
      if (total == null) {
        e('free: memoria no disponible');
        return;
      }
      final left = avail ?? freeKb ?? 0;
      String fmt(int kb) => '${(kb / 1024).toStringAsFixed(0)} MB';
      o('Mem: total ${fmt(total)}, usada ${fmt(total - left)}, libre ${fmt(left)}');
    } catch (_) {
      e('free: memoria no disponible');
    }
  }

  int? _meminfoKb(String raw, String key) {
    for (final line in raw.split('\n')) {
      if (!line.startsWith('$key:')) continue;
      final v = RegExp(r'(\d+)').firstMatch(line.split(':')[1]);
      return int.tryParse(v?.group(1) ?? '');
    }
    return null;
  }
}
