/// Capa aditiva de seguridad WhatsApp: KillSwitch, OptOut, Ventana 24h y Modo.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum WhatsAppDispatchMode { automatic, assistedShare }

enum CustomerServiceWindowStatus { inside24h, requiresTemplate }

/// Gestiona controles de seguridad y cumplimiento sin eliminar canales existentes.
final class WhatsAppSafetyLayer {
  WhatsAppSafetyLayer._();
  static final instance = WhatsAppSafetyLayer._();

  static const _killSwitchKey = 'nano.wa.kill_switch.v1';
  static const _optOutKey = 'nano.wa.opt_out.v1';
  static const _modeKey = 'nano.wa.dispatch_mode.v1';

  static final _optOutPhrases = RegExp(
    r'^(stop|baja|cancelar|unsubscribe)$|\b(no\s+m[aá]s\s+mensajes|dejar\s+de\s+recibir|darme\s+de\s+baja|no\s+me\s+escrib(an|as))\b',
    caseSensitive: false,
  );

  final ValueNotifier<bool> killSwitchListenable = ValueNotifier<bool>(false);
  final ValueNotifier<Set<String>> optOutListenable =
      ValueNotifier<Set<String>>(<String>{});

  bool _loaded = false;
  Future<void>? _loadingFuture;
  WhatsAppDispatchMode _mode = WhatsAppDispatchMode.automatic;

  bool get isKillSwitchActive => killSwitchListenable.value;
  Set<String> get optedOutContacts => optOutListenable.value;
  WhatsAppDispatchMode get dispatchMode => _mode;

  Future<void> ensureLoaded() => _loadingFuture ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      killSwitchListenable.value = prefs.getBool(_killSwitchKey) ?? false;
      final savedOptOuts = prefs.getStringList(_optOutKey) ?? const [];
      optOutListenable.value = savedOptOuts
          .map(_normalize)
          .where((e) => e.isNotEmpty)
          .toSet();
      final rawMode = prefs.getString(_modeKey);
      _mode = rawMode == WhatsAppDispatchMode.assistedShare.name
          ? WhatsAppDispatchMode.assistedShare
          : WhatsAppDispatchMode.automatic;
    } catch (_) {}
    _loaded = true;
  }

  /// Activa o desactiva el interruptor global de emergencia de envíos.
  Future<void> setKillSwitch(bool active) async {
    if (!_loaded) await ensureLoaded();
    killSwitchListenable.value = active;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_killSwitchKey, active);
    } catch (_) {}
  }

  /// Cambia la preferencia de modo entre Automático y Asistido (1 toque).
  Future<void> setDispatchMode(WhatsAppDispatchMode mode) async {
    if (!_loaded) await ensureLoaded();
    _mode = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_modeKey, mode.name);
    } catch (_) {}
  }

  /// Detecta si un mensaje entrante solicita explícitamente no recibir más mensajes.
  bool detectOptOutPhrase(String text) {
    final clean = text.trim();
    if (clean.isEmpty || clean.length > 160) return false;
    return _optOutPhrases.hasMatch(clean);
  }

  /// Verifica si un contacto o teléfono está en la lista de exclusión.
  bool isOptedOut(String identifier) {
    final normalized = _normalize(identifier);
    if (normalized.isEmpty) return false;
    final current = optOutListenable.value;
    if (current.contains(normalized)) return true;
    final digits = normalized.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 7 && current.contains(digits);
  }

  Future<void> addOptOut(String identifier) async {
    if (!_loaded) await ensureLoaded();
    final normalized = _normalize(identifier);
    if (normalized.isEmpty) return;
    final next = Set<String>.from(optOutListenable.value)..add(normalized);
    optOutListenable.value = next;
    await _persistOptOuts(next);
  }

  Future<void> removeOptOut(String identifier) async {
    if (!_loaded) await ensureLoaded();
    final normalized = _normalize(identifier);
    final next = Set<String>.from(optOutListenable.value)..remove(normalized);
    optOutListenable.value = next;
    await _persistOptOuts(next);
  }

  /// Evalúa si el contacto sigue dentro de la ventana de atención de 24 h (Cloud API).
  CustomerServiceWindowStatus evaluateWindow(
    DateTime? lastInboundAt, {
    DateTime? now,
  }) {
    if (lastInboundAt == null) return CustomerServiceWindowStatus.requiresTemplate;
    final refNow = now ?? DateTime.now();
    return refNow.difference(lastInboundAt) < const Duration(hours: 24)
        ? CustomerServiceWindowStatus.inside24h
        : CustomerServiceWindowStatus.requiresTemplate;
  }

  Future<void> _persistOptOuts(Set<String> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_optOutKey, items.toList()..sort());
    } catch (_) {}
  }

  static String _normalize(String raw) => raw.trim().toLowerCase();
}
