import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/browser_adblock_catalog.dart';
import '../domain/browser_webkit_filter_rules.dart';
import 'browser_brave_bindings.dart';
import 'browser_filter_store.dart';
import 'browser_webkit_bridge.dart';

/// Posee los filtros de la sesión; no abre páginas hasta compilar reglas locales.
class BrowserAdblockService extends ChangeNotifier {
  static bool _licensesRegistered = false;
  BrowserAdblockService({
    required this.onRulesChanged,
    required this.prepareNetwork,
  });

  final Future<void> Function() onRulesChanged;
  final Future<void> Function() prepareNetwork;
  final _store = BrowserFilterStore();
  Future<void>? _initialization;
  Future<void>? _refreshing;
  DateTime _updatedAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _lastAttempt;
  bool _disposed = false;
  bool ready = false;
  Object? initializationError;

  /// Inicialización compartida entre pestañas, con reintento explícito si falla.
  Future<void> initialize() => _initialization ??= _initialize();

  /// Compila en un isolate, publica reglas y habilita el WebView una sola vez.
  Future<void> _initialize() async {
    try {
      if (!_licensesRegistered) {
        LicenseRegistry.addLicense(() async* {
          yield LicenseEntryWithLineBreaks(
            ['Brave adblock-rust', 'EasyList', 'EasyPrivacy'],
            await rootBundle.loadString(
              'assets/config/nano_adblock_notice.txt',
            ),
          );
        });
        _licensesRegistered = true;
      }
      final snapshot = await _store.read();
      await _compile(snapshot.rules);
      await prepareNetwork();
      if (_disposed) return;
      _updatedAt = snapshot.updatedAt;
      ready = true;
      initializationError = null;
      notifyListeners();
      unawaited(refresh());
    } catch (error) {
      if (_disposed) return;
      initializationError = error;
      _initialization = null;
      notifyListeners();
    }
  }

  /// Actualiza al navegar, como máximo una vez al día y sin bucles en segundo plano.
  Future<void> refresh() async {
    if (_disposed || !ready || _refreshing != null) return;
    final now = DateTime.now().toUtc();
    if (now.difference(_updatedAt) < const Duration(days: 1) ||
        (_lastAttempt != null &&
            now.difference(_lastAttempt!) < const Duration(hours: 1))) {
      return;
    }
    _lastAttempt = now;
    final operation = _refresh(now);
    _refreshing = operation;
    try {
      await operation;
    } finally {
      _refreshing = null;
    }
  }

  /// Conserva la generación anterior ante errores de red; nunca vacía las reglas.
  Future<void> _refresh(DateTime now) async {
    try {
      final lists = await _store.download();
      if (_disposed) return;
      await _compile(lists.values.join('\n'));
      if (_disposed) return;
      _updatedAt = now;
      await onRulesChanged();
      await _store.save(lists, now);
    } catch (error) {
      debugPrint('Nano AdBlock: se conservan filtros locales ($error).');
    }
  }

  /// Añade respaldo propio a las listas y conserva excepciones ABP en WebKit.
  Future<void> _compile(String rules) async {
    final base = BrowserAdblockCatalog.blockedDomains
        .map((d) => '||$d^')
        .join('\n');
    final converted = await BrowserBraveBindings.load(
      '$base\n$rules',
      webkit: Platform.isIOS || Platform.isMacOS,
    );
    if (_disposed) return;
    await BrowserWebkitBridge.prepare(converted);
    if (_disposed) return;
    BrowserWebkitFilterRules.current = List.unmodifiable(
      converted.map(BrowserWebkitFilterRule.new),
    );
  }

  /// Cancela la red y evita notificaciones sobre proveedores destruidos.
  @override
  void dispose() {
    _disposed = true;
    _store.close();
    super.dispose();
  }
}
