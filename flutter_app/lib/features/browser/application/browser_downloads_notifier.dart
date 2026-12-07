// browser_downloads_notifier.dart — Gestor reactivo y persistente de descargas de Nano Browser.
//
// QUÉ HACE:
// Registra descargas activas, completadas y fallidas (`http`, `https`, `blob` y `data`) con
// tamaño, progreso, MIME verificado, hash SHA-256 y nivel de riesgo de Nano Download Guard.
//
// CÓMO FUNCIONA:
// Hidrata el historial desde `SharedPreferences` mediante [_BrowserDownloadsStorage],
// limita actualizaciones de progreso en memoria para no saturar disco y persiste al cerrar cada descarga.
//
// POR QUÉ EXISTE:
// Conserva los archivos verificados en `nano_downloads` y ofrece historial auditable (< 150 líneas).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/browser_download_record.dart';
import '../infrastructure/browser_download_guard.dart';

export '../domain/browser_download_record.dart';

part 'browser_downloads_storage.part.dart';

class BrowserDownloadsNotifier extends StateNotifier<List<BrowserDownloadRecord>> {
  static int _seq = 1;

  BrowserDownloadsNotifier({bool persist = true})
      : _persist = persist,
        super(const []) {
    if (_persist) {
      _prefs = SharedPreferences.getInstance();
      unawaited(_hydrate());
    }
  }

  final bool _persist;
  Future<SharedPreferences>? _prefs;
  bool _hydrated = false;
  bool _dirtyBeforeLoad = false;
  int _lastProgressTickMs = 0;

  Future<void> _hydrate() async {
    try {
      final prefs = await _prefs!;
      if (!mounted) return;
      state = _BrowserDownloadsStorage.restore(prefs, inFlight: state);
      _hydrated = true;
      if (_dirtyBeforeLoad) {
        _dirtyBeforeLoad = false;
        _persistNow();
      }
    } catch (_) {
      _hydrated = true;
    }
  }

  void _persistNow() {
    if (!_persist || _prefs == null) return;
    if (!_hydrated) {
      _dirtyBeforeLoad = true;
      return;
    }
    unawaited(_BrowserDownloadsStorage.write(_prefs!, state));
  }

  /// Registra el inicio de una nueva descarga y devuelve su identificador único.
  String startDownload({
    required String filename,
    required String sourceUrl,
    required String mimeType,
  }) {
    final id = 'dl_${DateTime.now().microsecondsSinceEpoch}_${_seq++}';
    final record = BrowserDownloadRecord(
      id: id,
      filename: filename,
      savedPath: '',
      sourceUrl: sourceUrl,
      mimeType: mimeType.isEmpty ? 'application/octet-stream' : mimeType,
      sizeBytes: 0,
      receivedBytes: 0,
      sha256: '',
      riskLevel: DownloadRiskLevel.low,
      status: BrowserDownloadStatus.downloading,
      createdAt: DateTime.now(),
    );
    state = [record, ...state].take(_BrowserDownloadsStorage.maxEntries).toList();
    _persistNow();
    return id;
  }

  /// Actualiza el progreso en memoria con limitación de frecuencia (120 ms) sin escribir a disco.
  void updateProgress(String id, {required int receivedBytes, required int totalBytes}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastProgressTickMs < 120 && receivedBytes != totalBytes) return;
    _lastProgressTickMs = now;
    final idx = state.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final next = List<BrowserDownloadRecord>.from(state);
    next[idx] = next[idx].copyWith(
      receivedBytes: receivedBytes,
      sizeBytes: totalBytes > 0 ? totalBytes : next[idx].sizeBytes,
    );
    state = next;
  }

  /// Marca una descarga como verificada y completada con su informe de seguridad.
  void completeDownload(String id, BrowserDownloadInspectionReport report) {
    final idx = state.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final next = List<BrowserDownloadRecord>.from(state);
    next[idx] = next[idx].copyWith(
      filename: report.filename,
      savedPath: report.path,
      mimeType: report.realMime,
      sizeBytes: report.sizeBytes,
      receivedBytes: report.sizeBytes,
      sha256: report.sha256,
      riskLevel: report.riskLevel,
      status: BrowserDownloadStatus.completed,
    );
    state = next;
    _persistNow();
  }

  /// Marca una descarga como fallida o cancelada y guarda el motivo.
  void failDownload(String id, String errorMessage) {
    final idx = state.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final next = List<BrowserDownloadRecord>.from(state);
    next[idx] = next[idx].copyWith(
      status: BrowserDownloadStatus.failed,
      errorMessage: errorMessage,
    );
    state = next;
    _persistNow();
  }

  /// Elimina un registro individual y opcionalmente borra su archivo local.
  Future<void> removeEntry(String id, {bool deleteFile = false}) async {
    final target = state.where((r) => r.id == id).firstOrNull;
    state = state.where((r) => r.id != id).toList();
    _persistNow();
    if (deleteFile && target != null && target.savedPath.isNotEmpty) {
      await _BrowserDownloadsStorage.safeDeleteFile(target.savedPath);
    }
  }

  /// Limpia del historial todas las descargas finalizadas (completadas o fallidas).
  void clearFinished() {
    state = state.where((r) => r.status == BrowserDownloadStatus.downloading).toList();
    _persistNow();
  }
}

final browserDownloadsProvider =
    StateNotifierProvider<BrowserDownloadsNotifier, List<BrowserDownloadRecord>>(
      (ref) => BrowserDownloadsNotifier(),
    );
