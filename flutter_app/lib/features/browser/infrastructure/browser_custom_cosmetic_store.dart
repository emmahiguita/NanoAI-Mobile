// browser_custom_cosmetic_store.dart — Reglas cosméticas por dominio y lista Auto-Shred.
//
// QUÉ HACE:
// Persiste en `SharedPreferences`: (1) selectores CSS ocultados manualmente por el usuario
// mediante el Element Picker (por dominio) y (2) dominios marcados para "Olvidar al cerrar"
// (Auto-Shred).
//
// CÓMO FUNCIONA:
// Mantiene mapas en memoria hidratados una sola vez y expone [injectSavedRules] para aplicar
// un `<style id="nano-custom-cosmetics">` limpio en cada `onLoadStop`.
//
// POR QUÉ EXISTE:
// Da a Nano Browser bloqueo visual persistente y auto-limpieza por sitio (< 155 líneas, SRP).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Almacén global ligero de reglas cosméticas propias del usuario y dominios Auto-Shred.
abstract final class BrowserCustomCosmeticStore {
  static const _cosmeticsKey = 'nano_browser_custom_cosmetics_v1';
  static const _autoShredKey = 'nano_browser_auto_shred_hosts_v1';
  static const int _maxRulesPerHost = 40;

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static Map<String, List<String>> _rules = {};
  static Set<String> _autoShred = {};
  static bool _loaded = false;

  static String normalizeHost(String raw) =>
      raw.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');

  /// Hidrata ambos almacenes una sola vez desde `SharedPreferences`.
  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawRules = prefs.getString(_cosmeticsKey);
      if (rawRules != null && rawRules.isNotEmpty) {
        final decoded = jsonDecode(rawRules);
        if (decoded is Map) {
          _rules = {
            for (final e in decoded.entries)
              if (e.value is List)
                normalizeHost(e.key.toString()): [
                  for (final v in (e.value as List))
                    if (v.toString().trim().isNotEmpty) v.toString().trim(),
                ],
          };
        }
      }
      final rawShred = prefs.getStringList(_autoShredKey);
      if (rawShred != null) {
        _autoShred = {for (final h in rawShred) normalizeHost(h)}..removeWhere((h) => h.isEmpty);
      }
      revision.value++;
    } catch (_) {}
  }

  /// Devuelve las reglas CSS guardadas para [rawHost].
  static List<String> rulesForHost(String rawHost) =>
      List<String>.unmodifiable(_rules[normalizeHost(rawHost)] ?? const []);

  /// Indica si [rawHost] debe destruirse automáticamente al cerrar su pestaña.
  static bool shouldAutoShred(String rawHost) =>
      rawHost.isNotEmpty && _autoShred.contains(normalizeHost(rawHost));

  /// Agrega un selector CSS seguro para [rawHost] y lo persiste.
  static Future<bool> addRule(String rawHost, String rawSelector) async {
    await ensureLoaded();
    final host = normalizeHost(rawHost);
    final sel = rawSelector.trim();
    if (host.isEmpty || sel.isEmpty || sel.length > 220 || sel.contains('{') || sel.contains('}')) {
      return false;
    }
    final list = List<String>.of(_rules[host] ?? const []);
    if (list.contains(sel)) return false;
    list.add(sel);
    if (list.length > _maxRulesPerHost) list.removeAt(0);
    _rules[host] = list;
    revision.value++;
    await _persistRules();
    return true;
  }

  /// Elimina un selector puntual de [rawHost].
  static Future<void> removeRule(String rawHost, String selector) async {
    await ensureLoaded();
    final host = normalizeHost(rawHost);
    final list = List<String>.of(_rules[host] ?? const [])..remove(selector);
    if (list.isEmpty) {
      _rules.remove(host);
    } else {
      _rules[host] = list;
    }
    revision.value++;
    await _persistRules();
  }

  /// Limpia todas las reglas cosméticas manuales de [rawHost].
  static Future<void> clearHost(String rawHost) async {
    await ensureLoaded();
    _rules.remove(normalizeHost(rawHost));
    revision.value++;
    await _persistRules();
  }

  /// Alterna la bandera "Olvidar al cerrar" para [rawHost] y devuelve el nuevo estado.
  static Future<bool> toggleAutoShred(String rawHost) async {
    await ensureLoaded();
    final host = normalizeHost(rawHost);
    if (host.isEmpty) return false;
    final added = _autoShred.contains(host) ? !_autoShred.remove(host) : _autoShred.add(host);
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_autoShredKey, _autoShred.toList()..sort());
    } catch (_) {}
    return added;
  }

  /// Inyecta un `<style id="nano-custom-cosmetics">` con las reglas guardadas del dominio.
  static Future<void> injectSavedRules(InAppWebViewController? ctrl, String rawUrl) async {
    if (ctrl == null) return;
    await ensureLoaded();
    final host = normalizeHost(Uri.tryParse(rawUrl)?.host ?? '');
    final rules = _rules[host];
    final css = (rules == null || rules.isEmpty) ? '' : '${rules.join(', ')} { display: none !important; visibility: hidden !important; }';
    final payload = jsonEncode(css);
    final js = '''
(function(){
  try {
    var id = 'nano-custom-cosmetics';
    var old = document.getElementById(id);
    var css = $payload;
    if (!css) { if (old) old.remove(); return; }
    if (!old) {
      old = document.createElement('style');
      old.id = id;
      (document.head || document.documentElement).appendChild(old);
    }
    old.textContent = css;
  } catch (_) {}
})();
''';
    unawaited(ctrl.evaluateJavascript(source: js).catchError((_) => null));
  }

  static Future<void> _persistRules() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cosmeticsKey, jsonEncode(_rules));
    } catch (_) {}
  }
}
