import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CachedHttpsEntry {
  final bool supported;
  final int checkedAtMs;

  const _CachedHttpsEntry({required this.supported, required this.checkedAtMs});

  Map<String, dynamic> toJson() => {'s': supported, 't': checkedAtMs};

  static _CachedHttpsEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final s = raw['s'];
    final t = raw['t'];
    if (s is! bool || t is! int) return null;
    return _CachedHttpsEntry(supported: s, checkedAtMs: t);
  }
}

/// Caché persistente `HttpsCapabilityCache` por dominio con TTL diferenciada.
///
/// QUÉ HACE:
/// - Evita repetir handshakes TLS en sitios ya verificados (7 días para HTTPS válido, 24 h para fallos).
/// - Persiste hasta 300 hosts normalizados en `SharedPreferences`.
class BrowserHttpsCapabilityCache {
  static const _kPrefsKey = 'nano_browser_https_capability_cache_v1';
  static const _maxEntries = 300;
  static const _supportedTtlMs = 7 * 24 * 60 * 60 * 1000;
  static const _unsupportedTtlMs = 24 * 60 * 60 * 1000;

  final Map<String, _CachedHttpsEntry> _entries = {};
  Future<void>? _loadFuture;
  bool _loaded = false;

  static String normalizeHost(String rawHost) =>
      rawHost.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');

  /// Asegura la carga inicial de la caché una única vez.
  Future<void> ensureLoaded() => _loadFuture ??= _loadFromPrefs();

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            final entry = _CachedHttpsEntry.fromJson(value);
            if (entry != null && !_isExpired(entry)) {
              _entries[key.toString()] = entry;
            }
          });
        }
      }
    } catch (error) {
      debugPrint('Nano HTTPS-First: caché omitida ($error).');
    } finally {
      _loaded = true;
    }
  }

  /// Lectura síncrona en memoria; dispara carga asíncrona perezosa si aún no se leyó.
  bool? lookupSync(String rawHost) {
    if (!_loaded) unawaited(ensureLoaded());
    final entry = _entries[normalizeHost(rawHost)];
    if (entry == null || _isExpired(entry)) return null;
    return entry.supported;
  }

  /// Guarda el resultado de capacidad TLS del dominio y persiste en segundo plano.
  void put(String rawHost, {required bool supported}) {
    final host = normalizeHost(rawHost);
    if (host.isEmpty) return;
    final existing = _entries[host];
    if (existing != null && existing.supported == supported && !_isExpired(existing)) {
      return;
    }
    if (_entries.length >= _maxEntries && !_entries.containsKey(host)) {
      _entries.remove(_entries.keys.first);
    }
    _entries[host] = _CachedHttpsEntry(
      supported: supported,
      checkedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    unawaited(_persist());
  }

  bool _isExpired(_CachedHttpsEntry entry) {
    final ttl = entry.supported ? _supportedTtlMs : _unsupportedTtlMs;
    return DateTime.now().millisecondsSinceEpoch - entry.checkedAtMs > ttl;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = _entries.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString(_kPrefsKey, jsonEncode(payload));
    } catch (_) {}
  }
}
