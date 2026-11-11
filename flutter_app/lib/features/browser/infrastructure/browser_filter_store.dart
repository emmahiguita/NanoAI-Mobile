import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

typedef BrowserFilterSnapshot = ({String rules, DateTime updatedAt});

/// Descarga únicamente listas oficiales HTTPS y conserva una generación atómica.
class BrowserFilterStore {
  static const _maxBytes = 8 * 1024 * 1024;
  static const _names = ['easylist', 'easyprivacy'];
  HttpClient? _client;
  bool _closed = false;

  /// Usa la caché validada o las listas incluidas para proteger el primer arranque.
  Future<BrowserFilterSnapshot> read() async {
    try {
      final file = await _file();
      if (await file.exists() && await file.length() <= _maxBytes) {
        final data = jsonDecode(await file.readAsString()) as Map;
        final lists = [for (final name in _names) data[name] as String];
        final date = DateTime.parse(data['updatedAt'] as String).toUtc();
        if (data['schema'] == 1 &&
            lists.every(_valid) &&
            !date.isAfter(DateTime.now().toUtc())) {
          return (rules: lists.join('\n'), updatedAt: date);
        }
      }
    } catch (_) {
      /* Una caché dañada nunca elimina los filtros incluidos. */
    }
    final lists = await Future.wait(
      _names.map(
        (name) => rootBundle.loadString('assets/config/nano_$name.txt'),
      ),
    );
    if (!lists.every(_valid)) throw StateError('Filtros incluidos inválidos.');
    final dates = lists.map((text) {
      final version = RegExp(r'! Version: (\d{12})').firstMatch(text)?.group(1);
      if (version == null) return DateTime.fromMillisecondsSinceEpoch(0);
      return DateTime.utc(
        int.parse(version.substring(0, 4)),
        int.parse(version.substring(4, 6)),
        int.parse(version.substring(6, 8)),
        int.parse(version.substring(8, 10)),
        int.parse(version.substring(10, 12)),
      );
    }).toList()..sort();
    return (rules: lists.join('\n'), updatedAt: dates.first);
  }

  /// Prepara ambas listas; un fallo no publica una actualización parcial.
  Future<Map<String, String>> download() async {
    if (_closed) throw StateError('Almacén de filtros cerrado.');
    _client ??= HttpClient()..connectionTimeout = const Duration(seconds: 15);
    final lists = <String, String>{};
    for (final name in _names) {
      lists[name] = await _download(name).timeout(
        const Duration(seconds: 45),
        onTimeout: () {
          _client?.close(force: true);
          _client = null;
          throw TimeoutException('Descarga de filtros agotada.');
        },
      );
    }
    if (lists.values.fold<int>(0, (n, text) => n + utf8.encode(text).length) >
        _maxBytes) {
      throw const FormatException('Generación de filtros demasiado grande.');
    }
    return lists;
  }

  /// Limita bytes, tiempo, redirecciones y formato antes de aceptar una lista.
  Future<String> _download(String name) async {
    final request = await _client!.getUrl(
      Uri.https('easylist.to', '/easylist/$name.txt'),
    );
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok ||
        response.contentLength > _maxBytes) {
      await response.drain<void>();
      throw const FormatException('Respuesta de filtros no válida.');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (_closed || bytes.length + chunk.length > _maxBytes) {
        throw const FormatException('Lista de filtros demasiado grande.');
      }
      bytes.addAll(chunk);
    }
    final text = utf8.decode(bytes);
    if (!_valid(text)) {
      throw const FormatException('Formato de filtros inválido.');
    }
    return text;
  }

  /// Persiste después de compilar; rename sustituye la generación anterior.
  Future<void> save(Map<String, String> lists, DateTime updatedAt) async {
    final file = await _file();
    final pending = File('${file.path}.pending');
    await pending.writeAsString(
      jsonEncode({
        'schema': 1,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        ...lists,
      }),
      flush: true,
    );
    await pending.rename(file.path);
  }

  /// Rechaza páginas HTML, respuestas truncadas y listas vacías.
  static bool _valid(String text) =>
      text.startsWith('[Adblock Plus ') &&
      text.length > 10000 &&
      text.length <= _maxBytes &&
      text.contains('\n! Title: Easy') &&
      text.split('\n').length > 1000;

  /// Aísla datos del bloqueador dentro del almacenamiento privado de Nano.
  Future<File> _file() async {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return File('${directory.path}/browser_filters_v1.json');
  }

  /// Cancela descargas al destruir el proveedor; no mantiene timers ni servicios.
  void close() {
    _closed = true;
    _client?.close(force: true);
  }
}
