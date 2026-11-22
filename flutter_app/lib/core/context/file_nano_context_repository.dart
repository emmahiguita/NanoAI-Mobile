import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'nano_context_codec.dart';
import 'nano_context_hub.dart';

/// Repositorio persistente en disco para [NanoContextHub] con escritura atómica
/// y ranking por relevancia, autoridad y recencia.
///
/// Reemplaza el almacenamiento volátil en RAM sin añadir dependencias externas
/// ni modificar el contrato de [NanoContextRepository].
class FileNanoContextRepository implements NanoContextRepository {
  FileNanoContextRepository({
    Future<Directory> Function()? directoryProvider,
    this.maxRecords = 500,
  }) : assert(maxRecords > 0),
       _directoryProvider = directoryProvider ?? _defaultDirectory;

  final Future<Directory> Function() _directoryProvider;
  final int maxRecords;

  final Map<String, NanoContextRecord> _records = {};
  final Map<String, NanoContextSelection> _selections = {};
  Future<void>? _initFuture;
  Future<void> _writeChain = Future<void>.value();

  static Future<Directory> _defaultDirectory() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}nano_context');
  }

  Future<void> _ensureLoaded() => _initFuture ??= _loadFromDisk();

  Future<void> _loadFromDisk() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) await dir.create(recursive: true);

    final recFile = File('${dir.path}${Platform.pathSeparator}records.jsonl');
    if (await recFile.exists()) {
      final lines = await recFile.readAsLines();
      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final decoded = jsonDecode(line);
          if (decoded is Map<String, dynamic>) {
            final rec = NanoContextCodec.recordFromJson(decoded);
            if (rec != null) _records[rec.id] = rec;
          }
        } catch (_) {
          // Ignora líneas corruptas sin perder el resto del historial.
        }
      }
    }

    final selFile = File('${dir.path}${Platform.pathSeparator}selections.json');
    if (await selFile.exists()) {
      try {
        final decoded = jsonDecode(await selFile.readAsString());
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              final sel = NanoContextCodec.selectionFromJson(
                entry.value as Map<String, dynamic>,
              );
              if (sel != null) _selections[sel.scopeId] = sel;
            }
          }
        }
      } catch (_) {
        // Archivo de selecciones corrupto no bloquea el arranque.
      }
    }
  }

  @override
  Future<void> upsertAll(Iterable<NanoContextRecord> records) async {
    await _ensureLoaded();
    var changed = false;
    for (final r in records) {
      _records[r.id] = r;
      changed = true;
    }
    if (!changed) return;
    _pruneIfNeeded();
    await _enqueueWrite(_flushRecords);
  }

  @override
  Future<List<NanoContextSearchHit>> search(NanoContextQuery query) async {
    await _ensureLoaded();
    final needle = query.text.trim().toLowerCase();
    final terms = needle
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 1)
        .toList(growable: false);
    final minAuthIdx = query.minimumAuthority?.index ?? 0;
    final hits = <NanoContextSearchHit>[];

    for (final r in _records.values) {
      if (query.projectId != null && r.projectId != query.projectId) continue;
      if (query.sourceKinds.isNotEmpty &&
          !query.sourceKinds.contains(r.provenance.sourceKind)) {
        continue;
      }
      if (r.provenance.authority.index < minAuthIdx) continue;

      final hay = r.text.toLowerCase();
      final exactPhrase = needle.isNotEmpty && hay.contains(needle);
      final matched = terms.where(hay.contains).length;
      if (needle.isNotEmpty && !exactPhrase && matched == 0) continue;

      final termRatio = terms.isEmpty ? 1.0 : matched / terms.length;
      final authBoost = r.provenance.authority.index * 0.2;
      final ageDays = DateTime.now()
          .toUtc()
          .difference(r.createdAt.toUtc())
          .inDays
          .clamp(0, 60);
      final recency = (60 - ageDays) / 600.0;
      final score = (exactPhrase ? 1.0 : termRatio * 0.8) + authBoost + recency;
      hits.add(NanoContextSearchHit(record: r, score: score));
    }

    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(query.limit).toList(growable: false);
  }

  @override
  Future<List<NanoContextRecord>> getByIds(Iterable<String> ids) async {
    await _ensureLoaded();
    final list = <NanoContextRecord>[];
    for (final id in ids) {
      final found = _records[id];
      if (found != null) list.add(found);
    }
    return list;
  }

  @override
  Future<void> saveSelection(NanoContextSelection selection) async {
    await _ensureLoaded();
    _selections[selection.scopeId] = selection;
    await _enqueueWrite(_flushSelections);
  }

  @override
  Future<NanoContextSelection?> loadSelection(String scopeId) async {
    await _ensureLoaded();
    return _selections[scopeId];
  }

  void _pruneIfNeeded() {
    if (_records.length <= maxRecords) return;
    final ordered = _records.values.toList()
      ..sort((a, b) {
        final byAuth = a.provenance.authority.index.compareTo(b.provenance.authority.index);
        return byAuth != 0 ? byAuth : a.createdAt.compareTo(b.createdAt);
      });
    final removeCount = _records.length - maxRecords;
    for (var i = 0; i < removeCount; i++) {
      _records.remove(ordered[i].id);
    }
  }

  Future<void> _enqueueWrite(Future<void> Function() task) {
    _writeChain = _writeChain.then((_) => task()).catchError((_) {});
    return _writeChain;
  }

  Future<void> _flushRecords() async {
    final dir = await _directoryProvider();
    final content = _records.values
        .map((r) => jsonEncode(NanoContextCodec.recordToJson(r)))
        .join('\n');
    await _atomicWrite('${dir.path}${Platform.pathSeparator}records.jsonl', content);
  }

  Future<void> _flushSelections() async {
    final dir = await _directoryProvider();
    final map = {
      for (final e in _selections.entries) e.key: NanoContextCodec.selectionToJson(e.value),
    };
    await _atomicWrite('${dir.path}${Platform.pathSeparator}selections.json', jsonEncode(map));
  }

  Future<void> _atomicWrite(String targetPath, String content) async {
    final tmp = File('$targetPath.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(targetPath);
  }
}
