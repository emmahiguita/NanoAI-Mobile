part of 'business_facts_providers.dart';

/// Posee la hidratación y la cola de escritura de hechos comerciales.
abstract class _BusinessFactsState extends StateNotifier<BusinessFacts> {
  _BusinessFactsState(this._store) : super(const BusinessFacts());

  final BusinessFactsStore _store;
  Future<void>? _loading;
  Future<void> _writeTail = Future<void>.value();
  Object? _loadError;

  /// Futuro compartido de la carga (idempotente — patrón del módulo).
  Future<void> get ready => _loading ??= _load();

  /// Conserva el catálogo leído y migra solo si la lectura original fue válida.
  Future<void> _load() async {
    try {
      final loaded = await _store.load();
      if (!mounted) return;
      final cleanProducts = _mergeProducts([], loaded.products);
      final profile = loaded.profile.isConfigured
          ? loaded.profile
          : customPreset.profile;
      state = loaded.copyWith(products: cleanProducts, profile: profile);
      _loadError = null;
      if (cleanProducts.length != loaded.products.length ||
          !loaded.profile.isConfigured) {
        await _store.save(state);
      }
    } on Object catch (error) {
      _loadError = error;
    }
  }

  /// Da a Tienda un error recuperable manteniendo la barrera global compatible.
  Future<void> requireReady() async {
    await ready;
    final error = _loadError;
    if (error != null) throw error;
  }

  /// Evita que una recarga aplique una copia anterior a un guardado pendiente.
  Future<void> reload() => _queue(() async => await (_loading = _load()));

  /// Nunca escribe sobre el valor inicial si falló la lectura de SQLite.
  Future<bool> _persist(BusinessFacts? Function(BusinessFacts) update) =>
      _queue(() async {
        try {
          await ready;
          if (_loadError != null) await (_loading = _load());
          if (!mounted || _loadError != null) return false;
          final next = update(state);
          if (next == null || !await _store.save(next)) return false;
          if (mounted) state = next;
          return true;
        } catch (_) {
          return false;
        }
      });

  /// Serializa recargas y escrituras para que cada cambio parta del estado vigente.
  Future<T> _queue<T>(Future<T> Function() work) {
    final operation = _writeTail.then((_) => work());
    _writeTail = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }
}
