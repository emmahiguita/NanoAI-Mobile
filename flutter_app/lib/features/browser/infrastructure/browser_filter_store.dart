import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'browser_filter_integrity_verifier.dart';

typedef BrowserFilterSnapshot = ({String rules, DateTime updatedAt});

/// Descarga únicamente listas oficiales HTTPS con verificación SHA-256,
/// protección anti-downgrade y persistencia atómica con respaldo de rollback.
class BrowserFilterStore {
  static const _maxBytes = BrowserFilterIntegrityVerifier.maxBytes;
  static const _names = ['easylist', 'easyprivacy'];
  HttpClient? _client;
  Map<String, String> _knownVersions = const {};
  bool _closed = false;

  /// Usa la caché verificada criptográficamente o las listas incluidas fuera de la UI.
  Future<BrowserFilterSnapshot> read() async {
    try {
      final file = await _file();
      final cached = await Isolate.run(() {
        if (!file.existsSync() || file.lengthSync() > _maxBytes) return null;
        final data = jsonDecode(file.readAsStringSync()) as Map;
        final date = DateTime.parse(data['updatedAt'] as String).toUtc();
        if (!BrowserFilterIntegrityVerifier.verifyStoredPayload(data, _names) ||
            date.isAfter(DateTime.now().toUtc())) {
          return null;
        }
        final lists = {for (final name in _names) name: data[name] as String};
        final versions = {
          for (final e in lists.entries)
            e.key: BrowserFilterIntegrityVerifier.extractVersion(e.value),
        };
        return (
          rules: lists.values.join('\n'),
          updatedAt: date,
          versions: versions,
        );
      });
      if (cached != null) {
        _knownVersions = cached.versions;
        return (rules: cached.rules, updatedAt: cached.updatedAt);
      }
    } catch (_) {
      /* Una caché dañada o manipulada nunca elimina los filtros incluidos. */
    }
    final lists = await Future.wait(
      _names.map(
        (name) => rootBundle.loadString('assets/config/nano_$name.txt'),
      ),
    );
    final bundled = await Isolate.run(() {
      if (!lists.every(BrowserFilterIntegrityVerifier.isStructurallyValid)) {
        throw StateError('Filtros incluidos inválidos.');
      }
      final versions = <String, String>{};
      final dates = <DateTime>[];
      for (var i = 0; i < _names.length; i++) {
        final version = BrowserFilterIntegrityVerifier.extractVersion(lists[i]);
        versions[_names[i]] = version;
        if (version.length >= 12) {
          dates.add(
            DateTime.utc(
              int.parse(version.substring(0, 4)),
              int.parse(version.substring(4, 6)),
              int.parse(version.substring(6, 8)),
              int.parse(version.substring(8, 10)),
              int.parse(version.substring(10, 12)),
            ),
          );
        } else {
          dates.add(DateTime.fromMillisecondsSinceEpoch(0));
        }
      }
      dates.sort();
      return (
        rules: lists.join('\n'),
        updatedAt: dates.first,
        versions: versions,
      );
    });
    _knownVersions = bundled.versions;
    return (rules: bundled.rules, updatedAt: bundled.updatedAt);
  }

  /// Descarga, valida sintaxis, rechaza envenenamiento y verifica monotonicidad anti-downgrade.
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
    if (!BrowserFilterIntegrityVerifier.isMonotonicUpgrade(
      incomingLists: lists,
      previousVersions: _knownVersions,
    )) {
      throw const FormatException('Actualización de filtros rechazada (downgrade).');
    }
    return lists;
  }

  /// Limita bytes, tiempo, redirecciones y valida estructura/ausencia de envenenamiento.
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
    if (!BrowserFilterIntegrityVerifier.isStructurallyValid(text)) {
      throw const FormatException('Formato o integridad de filtros inválida.');
    }
    return text;
  }

  /// Persiste `schema: 2` con manifiesto SHA-256, versiones y respaldo atómico de rollback.
  Future<void> save(Map<String, String> lists, DateTime updatedAt) async {
    final file = await _file();
    final manifest = await Isolate.run(() {
      final m = BrowserFilterIntegrityVerifier.buildManifest(lists);
      final pending = File('${file.path}.pending');
      pending.writeAsStringSync(
        jsonEncode({
          ...m.toJson(),
          'updatedAt': updatedAt.toUtc().toIso8601String(),
          ...lists,
        }),
        flush: true,
      );
      if (file.existsSync()) {
        try {
          file.copySync('${file.path}.prev');
        } catch (_) {}
      }
      pending.renameSync(file.path);
      return m;
    });
    _knownVersions = manifest.versions;
  }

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
