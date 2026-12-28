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

  /// Compila reglas esenciales instantáneas y difiere EasyList/EasyPrivacy a segundo plano.
  ///
  /// QUÉ HACE: Evita bloquear la primera apertura del WebView con I/O de disco y SHA-256.
  /// CÓMO FUNCIONA: Fase 1 activa los filtros esenciales en RAM (< 5 ms) y prepara red;
  ///   Fase 2 (`_upgradeLocalRules`) compila EasyList/EasyPrivacy sin frenar el primer pintado.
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
      await Future.wait([
        _initEngine(),
        _prepareNetworkSafe(),
      ]);
      if (_disposed) return;
      ready = true;
      initializationError = null;
      _refreshing = _upgradeLocalRules();
      notifyListeners();
    } catch (error, stack) {
      debugPrint('[NanoAdblock] _initialize error: $error\n$stack');
      if (_disposed) return;
      initializationError = error;
      _initialization = null;
      notifyListeners();
    }
  }

  /// Inicia Brave FFI y degrada al escudo Dart local si el binario nativo falla.
  Future<void> _initEngine() async {
    try {
      if (BrowserWebkitBridge.required) {
        await _publish(BrowserWebkitFilterRules.essential());
      } else {
        await BrowserBraveBindings.load(_essentialRules(), webkit: false);
      }
    } catch (error) {
      debugPrint('[NanoAdblock] Motor nativo no disponible, usando escudo local: $error');
    }
  }

  /// Prepara ServiceWorker y cookies sin bloquear la navegación si el WebView los rechaza.
  Future<void> _prepareNetworkSafe() async {
    try {
      await prepareNetwork();
    } catch (error) {
      debugPrint('[NanoAdblock] prepareNetwork omitido: $error');
    }
  }

  /// Reglas base mínimas en sintaxis ABP para proteger la primera navegación antes de EasyList.
  static String _essentialRules() {
    final domains = BrowserAdblockCatalog.blockedDomains.map((d) => '||$d^');
    const ytPaths = [
      '||youtube.com/api/stats/ads',
      '||youtube.com/pagead/',
      '||youtube.com/ptracking',
      '||youtube.com/get_midroll_info',
      '||youtube.com/ytcs/adinteraction',
    ];
    return [...domains, ...ytPaths].join('\n');
  }

  /// Completa las reglas completas en segundo plano sin frenar ni cerrar el navegador.
  Future<void> _upgradeLocalRules() async {
    try {
      final snapshot = await _store.read();
      if (_disposed) return;
      await _compile(snapshot.rules);
      if (_disposed) return;
      _updatedAt = snapshot.updatedAt;
      if (!_disposed) {
        await onRulesChanged();
      }
    } catch (error) {
      debugPrint('Nano AdBlock: se mantienen los filtros esenciales ($error).');
    } finally {
      _refreshing = null;
    }
    unawaited(refresh());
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
    await _publish(
      BrowserWebkitBridge.required
          ? [
              ...BrowserWebkitFilterRules.youTubeAds(),
              BrowserWebkitFilterRules.cosmeticHideRule(),
              ...converted,
            ]
          : converted,
    );
  }

  /// Publica reglas traducidas solo en WebKit y conserva la generación previa ante errores.
  Future<void> _publish(List<Map<String, dynamic>> rules) async {
    if (_disposed || !BrowserWebkitBridge.required) return;
    await BrowserWebkitBridge.prepare(rules);
    if (_disposed) return;
    BrowserWebkitFilterRules.current = List.unmodifiable(
      rules.map(BrowserWebkitFilterRule.new),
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
