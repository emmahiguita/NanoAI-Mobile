// browser_devtools_telemetry.dart — Estado y sesión acoplada de Nano DevTools.
//
// QUÉ HACE:
// Administra por pestaña buffers acotados de red, consola, elemento DOM seleccionado,
// revisiones de carga (`pageLoadRevision`) y modo acoplado (`isDockedOpen` + `preserveLog`).
//
// CÓMO FUNCIONA:
// Expone un [ChangeNotifier] con coalescencia de 80 ms para ingesta masiva (`_scheduleEmit`)
// evitando tormentas de rebuilds en páginas pesadas, y emisión inmediata para acciones de UI.
//
// POR QUÉ EXISTE:
// Permite inspección en vivo fluida a 60 FPS sin desmontar el WebView (< 199 líneas).
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/browser_service_snapshot.dart';

part 'browser_devtools_telemetry_ingest.part.dart';

final browserDevToolsTelemetryProvider =
    ChangeNotifierProvider<BrowserDevToolsTelemetry>((ref) => BrowserDevToolsTelemetry());

class _TabDevToolsLedger {
  final Map<String, BrowserInspectedResource> byId = {};
  final Map<String, String> latestIdByUrl = {};
  final Map<String, Map<String, String>> nativeHeadersByUrl = {};
  final List<BrowserConsoleEntry> console = [];
  BrowserInspectedElement? selectedElement;
  bool pickerActive = false;
  DateTime navStart = DateTime.now();
}

class BrowserDevToolsTelemetry extends ChangeNotifier {
  static const int _maxResources = 240;
  static const int _maxConsole = 180;
  final Map<String, _TabDevToolsLedger> _tabs = {};
  bool isDockedOpen = false;
  bool preserveLog = false;
  String activeSection = 'network';
  int pageLoadRevision = 0;
  String? lastCompletedTabId;
  int _activeInspectors = 0;
  int _nextResourceSeq = 1;
  Timer? _coalesceTimer;
  bool _disposed = false;

  /// Indica si hay alguna superficie DevTools abierta escuchando eventos en vivo.
  bool get isCaptureActive => isDockedOpen || _activeInspectors > 0;
  void attachInspectorSession() => _activeInspectors++;
  void detachInspectorSession() { if (_activeInspectors > 0) _activeInspectors--; }

  _TabDevToolsLedger _ledger(String tabId) =>
      _tabs.putIfAbsent(tabId, _TabDevToolsLedger.new);

  /// Emisión inmediata para acciones directas del usuario (abrir, cambiar pestaña, limpiar).
  void _emit() {
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    if (!_disposed) notifyListeners();
  }

  /// Agrupa ráfagas de red/consola en ventanas de 350 ms para evitar lag de UI en streaming.
  void _scheduleEmit() {
    if (_disposed || !isCaptureActive || _coalesceTimer != null) return;
    _coalesceTimer = Timer(const Duration(milliseconds: 350), () {
      _coalesceTimer = null;
      if (!_disposed && isCaptureActive) notifyListeners();
    });
  }

  List<BrowserInspectedResource> resourcesFor(String tabId) =>
      _tabs[tabId]?.byId.values.toList(growable: false) ?? const [];

  List<BrowserConsoleEntry> consoleFor(String tabId) =>
      List.unmodifiable(_tabs[tabId]?.console ?? const []);

  BrowserInspectedElement? selectedElementFor(String tabId) =>
      _tabs[tabId]?.selectedElement;

  bool isPickerActive(String tabId) => _tabs[tabId]?.pickerActive ?? false;

  void openDocked([String? section]) {
    isDockedOpen = true;
    if (section != null) activeSection = section;
    _emit();
  }

  void toggleDocked() {
    isDockedOpen = !isDockedOpen;
    _emit();
  }

  void closeDocked() {
    if (!isDockedOpen) return;
    isDockedOpen = false;
    _emit();
  }

  void setSection(String section) {
    if (activeSection == section) return;
    activeSection = section;
    _emit();
  }

  void setPreserveLog(bool value) {
    preserveLog = value;
    _emit();
  }

  void setPickerState(String tabId, bool active) {
    _ledger(tabId).pickerActive = active;
    _emit();
  }

  void setSelectedElement(String tabId, BrowserInspectedElement? element) {
    final l = _ledger(tabId);
    l.selectedElement = element;
    l.pickerActive = false;
    if (element != null) activeSection = 'elements';
    _emit();
  }

  void onNavigationStart(String tabId) {
    final l = _ledger(tabId);
    l.navStart = DateTime.now();
    l.pickerActive = false;
    if (!preserveLog) {
      l.byId.clear();
      l.latestIdByUrl.clear();
      l.nativeHeadersByUrl.clear();
      l.console.clear();
    }
    if (isCaptureActive) _emit();
  }

  /// Notifica fin de carga (`onLoadStop`) o enlace de controlador para refrescar DOM/Storage/PC7.
  void onNavigationComplete(String tabId) {
    if (!isCaptureActive) return;
    lastCompletedTabId = tabId;
    pageLoadRevision++;
    _emit();
  }

  void clearNetwork(String tabId) {
    final l = _tabs[tabId];
    if (l == null) return;
    l.byId.clear();
    l.latestIdByUrl.clear();
    _emit();
  }

  void clearConsole(String tabId) {
    _tabs[tabId]?.console.clear();
    _emit();
  }

  void removeTab(String tabId) {
    if (_tabs.remove(tabId) != null) _emit();
  }

  void removeMissing(Set<String> liveTabIds) {
    final stale = _tabs.keys.where((id) => !liveTabIds.contains(id)).toList();
    if (stale.isEmpty) return;
    for (final id in stale) {
      _tabs.remove(id);
    }
    _emit();
  }

  void _upsertResource(String tabId, BrowserInspectedResource res) {
    final l = _ledger(tabId);
    if (!l.byId.containsKey(res.id) && l.byId.length >= _maxResources) {
      final oldestKey = l.byId.keys.first;
      final oldest = l.byId.remove(oldestKey);
      if (oldest != null && l.latestIdByUrl[oldest.url] == oldestKey) l.latestIdByUrl.remove(oldest.url);
    }
    l.byId[res.id] = res;
    if (!l.latestIdByUrl.containsKey(res.url) && l.latestIdByUrl.length >= _maxResources) {
      l.latestIdByUrl.remove(l.latestIdByUrl.keys.first);
    }
    l.latestIdByUrl[res.url] = res.id;
  }

  @override
  void dispose() {
    _disposed = true;
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _tabs.clear();
    super.dispose();
  }
}
